require "rails_helper"

# Acceptance (ticket "TV mode: link state readable by the game master and
# extension signal broadcast to the screens").
#
# Contract asked of the developer, on top of spec/support/tv_link_helpers.rb:
#   GET /parties/:party_id/tv_link (JSON), game master of the party only
#     -> { "active": true, "expires_at": "<UTC ISO 8601>" } when a usable link exists
#     -> { "active": false } otherwise (no link, cut link, expired link)
#   No other key: never the URL, the secret or its digest.
#   POST /parties/:party_id/tv_link/extend, once it succeeds, broadcasts
#     { "event": "tv_extended" } on TvChannel.screen_stream(party_id) and
#     { "event": "tv_extended", "expires_at": "<new deadline>" } on
#     TvChannel.game_master_stream(party_id); nothing when it is refused.
RSpec.describe "TV link state and extension signal", type: :request do
  include AccountsHelpers
  include TvLinkHelpers

  UTC_ISO8601 = /\A\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(\.\d+)?Z\z/

  let(:party) { create(:party, name: TvLinkHelpers::PARTY_NAME) }
  let(:gm) { create(:user) }
  let(:player) { create(:user) }
  let(:other_party) { create(:party) }
  let(:gm_of_other_party) { create(:user) }

  before do
    create(:party_membership, :game_master, party: party, user: gm)
    create(:party_membership, :player, party: party, user: player)
    create(:party_membership, :game_master, party: other_party, user: gm_of_other_party)
    use_test_queue_adapter
    ActionCable.server.pubsub.clear
  end

  after { restore_queue_adapter }

  def signed_in(user)
    open_session.tap { |session| login(session, user) }
  end

  def read_state(session, party_id: party.id)
    api(session, :get, "/parties/#{party_id}/tv_link")
  end

  def current_link = TvLink.find_by!(party_id: party.id, revoked_at: nil)

  # Asserts the body tells nothing about a link of the party.
  def expect_no_link_trace(response, opened)
    body = response.body
    expect(body).not_to include("active")
    expect(body).not_to include("expires_at")
    expect(body).not_to include(opened["expires_at"])
    expect(body).not_to include(secret_of(opened["url"]))
  end

  describe "reading the link state: who may read it" do
    let!(:opened) { open_link(party, gm) }

    it "refuses a player of the party, without revealing the existence or the deadline of a link" do
      response = read_state(signed_in(player))

      expect(response.status).to be_in([ 403, 404 ])
      expect_no_link_trace(response, opened)
    end

    it "gives the game master of another party Q a 404, without revealing the existence or the deadline of a link" do
      session = signed_in(gm_of_other_party)
      response = read_state(session)
      unknown = read_state(session, party_id: party.id + 1_000_000)

      expect(response).to have_http_status(:not_found)
      expect_no_link_trace(response, opened)
      expect(comparable_body(response)).to eq(comparable_body(unknown))
    end

    it "sends a visitor to the sign-in page, without revealing the existence or the deadline of a link" do
      session = open_session
      session.get link_path(party)

      expect(session.response).to be_redirect
      expect(session.response.location).to include("/users/sign_in")
      expect_no_link_trace(session.response, opened)
    end
  end

  describe "reading the link state as the game master" do
    it "answers { active: true, expires_at: <UTC ISO 8601> } for an active link, and no other key" do
      open_link(party, gm)

      response = read_state(signed_in(gm))

      expect(response).to have_http_status(:ok)
      json = JSON.parse(response.body)
      expect(json.keys).to contain_exactly("active", "expires_at")
      expect(json["active"]).to be(true)
      expect(json["expires_at"]).to match(UTC_ISO8601)
      expect(Time.iso8601(json["expires_at"])).to be_within(1.second).of(current_link.expires_at)
    end

    it "never returns the URL, the secret or its digest for an active link" do
      opened = open_link(party, gm)

      body = read_state(signed_in(gm)).body

      expect(body).not_to include(secret_of(opened["url"]))
      expect(body).not_to include(slug_of(opened["url"]))
      expect(body).not_to include(current_link.secret_digest)
      expect(body).not_to include("/tv/")
      expect(body).not_to match(/url|secret|digest/i)
    end

    it "answers { active: false } when the party has no link" do
      response = read_state(signed_in(gm))

      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)).to eq("active" => false)
    end

    it "answers { active: false } once the link is cut" do
      open_link(party, gm)
      session = signed_in(gm)
      expect(api(session, :delete, link_path(party))).to be_successful

      response = read_state(session)

      expect(response).to have_http_status(:ok)
      expect(JSON.parse(response.body)).to eq("active" => false)
    end

    it "answers { active: false } once the link is expired" do
      open_link(party, gm)

      travel_to(Time.current + TvLink::LIFETIME + 1.minute) do
        response = read_state(signed_in(gm))

        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body)).to eq("active" => false)
      end
    end
  end

  describe "extension signal" do
    let!(:opened) { open_link(party, gm) }

    def tv_extended_on(stream)
      messages_on(stream).select { |message| message["event"] == "tv_extended" }
    end

    def screen_signals = tv_extended_on(TvChannel.screen_stream(party.id))

    def game_master_signals = tv_extended_on(TvChannel.game_master_stream(party.id))

    def extend_as(user, with_token: true)
      with_forgery_protection do
        session = signed_in(user)
        token = with_token ? meta_csrf_token(session) : nil
        api(session, :post, "#{link_path(party)}/extend", token: token)
      end
    end

    it "broadcasts { event: tv_extended } on the screen stream, without deadline nor other data" do
      expect(extend_as(gm)).to be_successful

      expect(screen_signals).to eq([ { "event" => "tv_extended" } ])
    end

    it "broadcasts { event: tv_extended, expires_at: <new deadline> } on the game master stream" do
      response = extend_as(gm)
      expect(response).to be_successful
      new_deadline = JSON.parse(response.body)["expires_at"]

      expect(game_master_signals.size).to eq(1)
      signal = game_master_signals.first
      expect(signal.keys).to contain_exactly("event", "expires_at")
      expect(signal["expires_at"]).to match(UTC_ISO8601)
      expect(Time.iso8601(signal["expires_at"])).to eq(Time.iso8601(new_deadline))
      expect(Time.iso8601(signal["expires_at"])).to be_within(1.second).of(current_link.expires_at)
    end

    it "broadcasts nothing when a player tries to extend" do
      expect(extend_as(player).status).to be_in([ 403, 404 ])

      expect(screen_signals).to be_empty
      expect(game_master_signals).to be_empty
    end

    it "broadcasts nothing when the game master extends without a CSRF token" do
      expect(extend_as(gm, with_token: false)).to have_http_status(:unprocessable_content)

      expect(screen_signals).to be_empty
      expect(game_master_signals).to be_empty
    end
  end

  describe "documentation" do
    let(:tv_doc) { Rails.root.join("docs/vue-tv.md").read }
    let(:realtime_doc) { Rails.root.join("docs/flux-temps-reel.md").read }

    it "describes the link state reading (GET …/tv_link) in docs/vue-tv.md" do
      expect(tv_doc).to match(%r{GET [^\n`]*tv_link(?![/\w])})
    end

    it "describes the tv_extended event in docs/vue-tv.md and docs/flux-temps-reel.md" do
      expect(tv_doc).to include("tv_extended")
      expect(realtime_doc).to include("tv_extended")
    end
  end
end

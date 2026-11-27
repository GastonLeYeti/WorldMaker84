require "rails_helper"

# Acceptance (ticket "Partie fermée : révoquer le lien du mode TV et déconnecter
# les écrans"). Contract: closing a party (POST /parties/:id/close by its game
# master, or Party#close) revokes the party's active TV link, exactly like a
# cut, and disconnects the screens opened with it. Once the party is closed the
# game master cannot open anything (PartyScoped refuses every mutation), so the
# revocation must be automatic. Helpers: spec/support/tv_link_helpers.rb and
# spec/support/party_closing_helpers.rb.
RSpec.describe "TV link of a closed party", type: :request do
  include AccountsHelpers
  include TvLinkHelpers
  include PartyClosingHelpers
  include ActionCable::Channel::TestCase::Behavior

  # Resolved lazily so that a missing channel fails the examples, not the load.
  before { self.class.tests TvChannel }

  let(:party) { create(:party, :ready, name: "Les Brumes d'Ys") }
  let(:other_party) { create(:party, :ready, name: "Table voisine") }
  let(:gm) { create(:user) }
  let(:other_gm) { create(:user) }
  let(:player) { create(:user) }
  let(:start) { Time.zone.local(2026, 10, 10, 9, 0, 0) }

  before do
    create(:party_membership, :game_master, party: party, user: gm)
    create(:party_membership, :player, party: party, user: player)
    create(:party_membership, :game_master, party: other_party, user: other_gm)
    use_test_queue_adapter
    travel_to(start)
  end

  after do
    restore_queue_adapter
    travel_back
  end

  # Closes +target+ through the real route, as its game master, in JSON.
  def close_by_request(target, user)
    session = open_session
    login(session, user)
    session.post close_path(target), params: { name_confirmation: target.name }.to_json, headers: TvLinkHelpers::JSON_HEADERS
    expect(session.response).to be_successful, "closing refused: #{session.response.status} #{session.response.body}"
  end

  def current_link(target) = TvLink.where(party_id: target.id).order(:id).last

  def subscribe_screen(link, target)
    stub_connection current_user: nil, tv_link: link
    subscribe(party_id: target.id)
  end

  # Like TvLinkHelpers#disconnected?, but false (instead of an error) while
  # nothing has been broadcast yet on the test pubsub.
  def screen_disconnected?(link)
    return false if ActionCable.server.pubsub.instance_variable_get(:@channels_data).nil?

    disconnected?(link)
  end

  def unknown_page = tv_get("2026-10-04-les-brumes-dys-#{random_secret}")

  shared_examples "a closing path" do
    let!(:opened) { open_link(party, gm) }
    let!(:link) { current_link(party) }

    it "answers the link of the closed party exactly like an unknown link (404, no trace of the table)" do
      baseline = unknown_page
      expect(tv_get(slug_of(opened["url"]))).to have_http_status(:ok)

      close_party_now

      response = tv_get(slug_of(opened["url"]))
      expect(response).to have_http_status(:not_found)
      expect(comparable_body(response)).to eq(comparable_body(baseline))
      expect(comparable_headers(response)).to eq(comparable_headers(baseline))
      expect(response.body).not_to match(/Brumes|Ys/)
    end

    it "revokes the link in the database and leaves no usable link" do
      close_party_now

      expect(link.reload.revoked_at).to be_within(5.seconds).of(Time.current)
      expect(TvLink.usable.where(party_id: party.id)).to be_empty
      expect(active_links(party)).to be_empty
    end

    it "rejects a new subscription of the screen that presents the secret of the closed party" do
      close_party_now

      subscribe_screen(link.reload, party)

      expect(subscription).to be_rejected
      expect(subscription.streams).to be_empty
    end

    it "interrupts the connections opened with the link (the server disconnects the screen)" do
      subscribe_screen(link, party)
      expect(subscription).to be_confirmed
      expect(screen_disconnected?(link)).to be(false)

      close_party_now

      expect(screen_disconnected?(link)).to be(true)
    end
  end

  describe "when the game master closes the party through the route" do
    let(:close_party_now) { close_by_request(party, gm) }

    it_behaves_like "a closing path"
  end

  describe "when the party is closed through Party#close" do
    let(:close_party_now) { expect(party.close).to be(true) }

    it_behaves_like "a closing path"
  end

  describe "closing a party that never had a TV link" do
    it "still closes, and creates no link" do
      close_by_request(party, gm)

      expect(party.reload).to be_closed
      expect(TvLink.where(party_id: party.id)).to be_empty
    end
  end

  describe "no new link on a closed party (forged requests, valid CSRF token)" do
    before { close_directly(party) }

    {
      "open" => [ :post, "" ],
      "regenerate" => [ :post, "/regenerate" ],
      "extend" => [ :post, "/extend" ]
    }.each do |action, (verb, suffix)|
      %i[gm player].each do |role|
        it "refuses '#{action}' sent by the #{role} and creates no link" do
          with_forgery_protection do
            session = open_session
            login(session, role == :gm ? gm : player)
            token = meta_csrf_token(session)

            session.public_send(verb, "#{link_path(party)}#{suffix}", headers: TvLinkHelpers::JSON_HEADERS.merge("X-CSRF-Token" => token))

            expect(session.response.status).to be_between(400, 499)
          end

          expect(TvLink.where(party_id: party.id)).to be_empty
          expect(active_links(party)).to be_empty
        end
      end
    end

    it "does not hand the game master a secret in the answer" do
      session = open_session
      login(session, gm)
      api(session, :post, link_path(party))

      expect(session.response.body).not_to match(%r{/tv/})
    end
  end

  describe "the link of another party Q" do
    let!(:opened_p) { open_link(party, gm) }
    let!(:opened_q) { open_link(other_party, other_gm) }
    let!(:link_p) { current_link(party) }
    let!(:link_q) { current_link(other_party) }

    before do
      subscribe_screen(link_q, other_party)
      expect(subscription).to be_confirmed
      close_by_request(party, gm)
    end

    it "stays active, is not revoked and keeps its page" do
      expect(link_q.reload.revoked_at).to be_nil
      expect(TvLink.usable.where(party_id: other_party.id).count).to eq(1)
      expect(tv_get(slug_of(opened_q["url"]))).to have_http_status(:ok)
    end

    it "keeps its screen connected and its subscription accepted" do
      expect(screen_disconnected?(link_q)).to be(false)

      subscribe_screen(link_q, other_party)

      expect(subscription).to be_confirmed
      expect(subscription.streams).not_to be_empty
    end

    it "leaves the closed party P revoked and disconnected (control)" do
      expect(link_p.reload.revoked_at).not_to be_nil
      expect(screen_disconnected?(link_p)).to be(true)
    end
  end

  describe "the jobs scheduled for the link of a closed party" do
    let!(:opened) { open_link(party, gm) }
    let!(:link) { current_link(party) }

    before { close_by_request(party, gm) }

    it "leave the link revoked once the deadlines are passed, without error" do
      revoked_at = link.reload.revoked_at
      travel_to(start + 11.hours)
      run_due_jobs
      travel_to(start + 12.hours + 1.minute)

      expect { run_due_jobs }.not_to raise_error
      expect(link.reload.revoked_at).to eq(revoked_at)
      expect(TvLink.usable.where(party_id: party.id)).to be_empty
    end

    it "broadcast no end-of-mode signal for the closed party" do
      travel_to(start + 11.hours)
      run_due_jobs
      travel_to(start + 12.hours + 1.minute)
      run_due_jobs

      [ TvChannel.screen_stream(party.id), TvChannel.game_master_stream(party.id) ].each do |stream|
        expect(messages_on(stream).map { |message| message["event"] }).not_to include("tv_ending_soon")
      end
    end
  end
end

# The cable connection of a screen presenting the secret of a closed party.
RSpec.describe "ApplicationCable::Connection with the secret of a closed party", type: :request do
  include AccountsHelpers
  include TvLinkHelpers
  include PartyClosingHelpers
  include ActionCable::Connection::TestCase::Behavior

  before { self.class._connection_class = ApplicationCable::Connection }

  let(:party) { create(:party, :ready, name: "Les Brumes d'Ys") }
  let(:gm) { create(:user) }

  before do
    create(:party_membership, :game_master, party: party, user: gm)
    use_test_queue_adapter
  end

  after { restore_queue_adapter }

  it "is rejected once the game master closed the party" do
    secret = secret_of(open_link(party, gm)["url"])
    expect { connect "/cable", params: { tv_secret: secret } }.not_to raise_error
    session = open_session
    login(session, gm)
    session.post close_path(party), params: { name_confirmation: party.name }.to_json, headers: TvLinkHelpers::JSON_HEADERS

    expect { connect "/cable", params: { tv_secret: secret } }.to raise_error(ActionCable::Connection::Authorization::UnauthorizedError)
  end
end

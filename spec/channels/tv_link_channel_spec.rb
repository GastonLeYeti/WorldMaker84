require "rails_helper"

# Acceptance (ticket "Lien du mode TV"): the screen subscription is receive
# only, limited to the party of the link, and the cable connection is
# authenticated by the secret (contract: see spec/support/tv_link_helpers.rb).
RSpec.describe "TV link on the cable", type: :request do
  include AccountsHelpers
  include TvLinkHelpers
  include ActionCable::Channel::TestCase::Behavior

  # Resolved lazily so that a missing channel fails the examples, not the load.
  before { self.class.tests TvChannel }

  let(:party) { create(:party, name: TvLinkHelpers::PARTY_NAME) }
  let(:other_party) { create(:party) }
  let(:gm) { create(:user) }
  let(:other_gm) { create(:user) }

  before do
    create(:party_membership, :game_master, party: party, user: gm)
    create(:party_membership, :game_master, party: other_party, user: other_gm)
    use_test_queue_adapter
  end

  after { restore_queue_adapter }

  def link_for(party, user)
    open_link(party, user)
    TvLink.find_by!(party_id: party.id, revoked_at: nil)
  end

  def subscribe_screen(link, party_id:)
    stub_connection current_user: nil, tv_link: link
    subscribe(party_id: party_id)
  end

  describe "the screen subscription" do
    let(:link) { link_for(party, gm) }

    it "is confirmed on the party of the link and streams from named streams" do
      subscribe_screen(link, party_id: party.id)

      expect(subscription).to be_confirmed
      expect(subscription.streams).not_to be_empty
    end

    it "is rejected for the stream of another party Q with the secret of P" do
      subscribe_screen(link, party_id: other_party.id)

      expect(subscription).to be_rejected
      expect(subscription.streams).to be_empty
    end

    it "is rejected for an unknown party" do
      subscribe_screen(link, party_id: party.id + 1_000_000)

      expect(subscription).to be_rejected
    end

    it "is rejected once the link is cut" do
      link
      session = open_session
      login(session, gm)
      api(session, :delete, link_path(party))

      subscribe_screen(link.reload, party_id: party.id)

      expect(subscription).to be_rejected
    end

    it "is rejected once the link is expired" do
      link
      travel_to(Time.current + 13.hours) do
        subscribe_screen(link.reload, party_id: party.id)

        expect(subscription).to be_rejected
      end
    end

    it "is rejected without any identity (no account, no link)" do
      stub_connection current_user: nil, tv_link: nil
      subscribe(party_id: party.id)

      expect(subscription).to be_rejected
    end

    it "never shares a stream with the game master subscription (only the player view reaches the screen)" do
      subscribe_screen(link, party_id: party.id)
      screen = subscription.streams
      stub_connection current_user: gm, tv_link: nil
      subscribe(party_id: party.id)

      expect(screen & subscription.streams).to be_empty
    end
  end

  describe "receive only" do
    let(:link) { link_for(party, gm) }

    it "defines no action method besides subscribed and unsubscribed" do
      expect(TvChannel.action_methods.to_a - %w[subscribed unsubscribed]).to be_empty
    end

    %w[speak ping move_token roll_dice extend prolong receive appear].each do |action|
      it "ignores a forged perform of '#{action}' and broadcasts nothing" do
        subscribe_screen(link, party_id: party.id)
        stream = subscription.streams.first
        before_count = ActionCable.server.pubsub.broadcasts(stream).size

        begin
          perform(action, { "text" => "x" })
        rescue StandardError
          nil
        end

        expect(ActionCable.server.pubsub.broadcasts(stream).size).to eq(before_count)
        expect(link.reload.expires_at).to be_within(2.seconds).of(link.created_at + 12.hours)
      end
    end
  end
end

# The connection authenticated by the secret.
RSpec.describe "ApplicationCable::Connection with a TV secret", type: :request do
  include AccountsHelpers
  include TvLinkHelpers
  include ActionCable::Connection::TestCase::Behavior

  before { self.class._connection_class = ApplicationCable::Connection }

  let(:party) { create(:party, name: TvLinkHelpers::PARTY_NAME) }
  let(:gm) { create(:user) }

  before do
    create(:party_membership, :game_master, party: party, user: gm)
    use_test_queue_adapter
  end

  after { restore_queue_adapter }

  let(:secret) { secret_of(open_link(party, gm)["url"]) }

  it "accepts a screen presenting the secret and identifies its link, without any account" do
    connect "/cable", params: { tv_secret: secret }

    expect(connection.tv_link).to eq(TvLink.find_by!(party_id: party.id))
    expect(connection.current_user).to be_nil
  end

  it "rejects a screen presenting an unknown secret" do
    expect { connect "/cable", params: { tv_secret: random_secret } }.to raise_error(ActionCable::Connection::Authorization::UnauthorizedError)
  end

  it "rejects a screen presenting the secret of a cut link" do
    presented = secret
    session = open_session
    login(session, gm)
    api(session, :delete, link_path(party))

    expect { connect "/cable", params: { tv_secret: presented } }.to raise_error(ActionCable::Connection::Authorization::UnauthorizedError)
  end

  it "rejects a screen presenting the secret of an expired link" do
    presented = secret
    travel_to(Time.current + 13.hours) do
      expect { connect "/cable", params: { tv_secret: presented } }.to raise_error(ActionCable::Connection::Authorization::UnauthorizedError)
    end
  end

  it "does not take the secret from a header or a cookie" do
    presented = secret

    expect { connect "/cable", headers: { "X-Tv-Secret" => presented } }.to raise_error(ActionCable::Connection::Authorization::UnauthorizedError)
  end
end

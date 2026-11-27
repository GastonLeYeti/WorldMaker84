require "rails_helper"

# Acceptance (ticket "Lancement asynchrone de la génération d'une partie"): the
# personal channel of the game master carries the outcome of the generation. It
# is receive-only: nothing, not even a generation, can be triggered through it.
# The contract (PartyGenerationChannel streams `stream_for current_user`) is in
# spec/support/party_generation_job_helpers.rb.
RSpec.describe "Party generation channel", type: :channel do
  include PartyGenerationJobHelpers

  let(:account) { create(:user) }
  let(:other_account) { create(:user) }

  # Resolved lazily so that a missing class fails the examples, not the load.
  let(:channel_class) { PartyGenerationChannel }

  before do
    self.class.tests channel_class
    stub_connection current_user: account
  end

  def stream_of(user) = channel_class.broadcasting_for(user)

  describe "subscription" do
    it "is confirmed for a signed-in account and streams from its own personal stream only" do
      subscribe

      expect(subscription).to be_confirmed
      expect(subscription.streams).to contain_exactly(stream_of(account))
    end

    it "never streams from the personal stream of another account, whatever the parameters" do
      subscribe(user_id: other_account.id, party_id: create(:party).id)

      expect(subscription.streams).to contain_exactly(stream_of(account))
      expect(subscription.streams).not_to include(stream_of(other_account))
    end

    it "carries an event broadcast by the server to the account" do
      subscribe

      expect { channel_class.broadcast_to(account, { "event" => "generation_ready", "party_id" => 1 }) }
        .to have_broadcasted_to(account).from_channel(channel_class)
    end

    it "does not carry an event broadcast to another account" do
      subscribe

      expect { channel_class.broadcast_to(other_account, { "event" => "generation_ready" }) }
        .not_to have_broadcasted_to(account).from_channel(channel_class)
    end
  end

  describe "receive-only (nothing is triggered over the WebSocket)" do
    before { subscribe }

    it "defines no action method besides subscribed and unsubscribed" do
      expect(channel_class.action_methods.to_a - %w[subscribed unsubscribed]).to be_empty
    end

    it "defines no public instance method besides subscribed and unsubscribed" do
      public_methods = channel_class.public_instance_methods(false).map(&:to_s) - %w[subscribed unsubscribed]

      expect(public_methods).to be_empty
    end

    %w[generate launch regenerate retry create_party speak receive].each do |action|
      it "ignores a forged perform of '#{action}': no job is enqueued, nothing is broadcast, no status changes" do
        party = create(:party, :generating)
        create(:party_membership, :game_master, party: party, user: account)

        with_test_queue_adapter do
          expect { perform action.to_sym, { party_id: party.id } }.not_to have_enqueued_job(PartyGenerationJob)
        end
        expect(broadcasts_to(account)).to be_empty
        expect(party.reload.status).to eq(Party.statuses.fetch("generating"))
      end
    end
  end
end

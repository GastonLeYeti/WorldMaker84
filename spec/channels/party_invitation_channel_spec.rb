require "rails_helper"

# Acceptance (ticket "Inviter un joueur par son identifiant lisible"),
# criteria 4 and 5: the invitation event is carried on the personal channel of
# the invitee only; nobody can subscribe to another account's stream; the
# channel is receive-only. The contract is at the top of
# spec/support/party_invitation_helpers.rb.
RSpec.describe "Party invitation channel", type: :channel do
  let(:account) { create(:user) }
  let(:other_account) { create(:user) }
  let(:channel_class) { PartyInvitationChannel }

  before do
    self.class.tests channel_class
    stub_connection current_user: account
  end

  def stream_of(user) = channel_class.broadcasting_for(user)

  describe "subscription (criterion 4)" do
    it "streams from the personal stream of the signed-in account only" do
      subscribe

      expect(subscription).to be_confirmed
      expect(subscription.streams).to contain_exactly(stream_of(account))
    end

    it "never streams from the personal stream of another account, whatever the parameters" do
      subscribe(user_id: other_account.id, party_id: create(:party).id, readable_id: other_account.readable_id)

      expect(subscription.streams).to contain_exactly(stream_of(account))
      expect(subscription.streams).not_to include(stream_of(other_account))
    end

    it "does not carry an event broadcast to another account" do
      subscribe

      expect { channel_class.broadcast_to(other_account, { "event" => "party_invitation_received" }) }
        .not_to have_broadcasted_to(account).from_channel(channel_class)
    end
  end

  describe "receive-only (criterion 5)" do
    before { subscribe }

    it "defines no action method besides subscribed and unsubscribed" do
      expect(channel_class.action_methods.to_a - %w[subscribed unsubscribed]).to be_empty
    end

    it "defines no public instance method besides subscribed and unsubscribed" do
      public_methods = channel_class.public_instance_methods(false).map(&:to_s) - %w[subscribed unsubscribed]

      expect(public_methods).to be_empty
    end

    %w[create invite accept decline broadcast speak receive revoke].each do |action|
      it "ignores a forged perform of '#{action}': no invitation is created or changed, nothing is broadcast" do
        party = create(:party)
        create(:party_membership, :game_master, party: party, user: other_account)
        invitation = create(:party_invitation, party: party, creator: other_account, invited_user: account)
        before_state = PartyInvitation.order(:id).map(&:attributes)

        expect { perform action.to_sym, { party_id: party.id, readable_id: other_account.readable_id, id: invitation.id } }
          .not_to have_broadcasted_to(other_account).from_channel(channel_class)
        expect(PartyInvitation.order(:id).map(&:attributes)).to eq(before_state)
      end
    end
  end
end

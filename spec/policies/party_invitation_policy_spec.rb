require "rails_helper"

# Acceptance (ticket "Modele PartyInvitation"), criteria 1 and 5: invitations of
# a party are managed by its game master only; an invited account sees its own
# pending nominative invitations; everybody else sees nothing and a forged
# identifier is an unknown record (RecordNotFound, rendered as a 404; a visitor
# is redirected to the sign-in by the authentication layer). The contract is at
# the top of spec/factories/party_invitations.rb.
RSpec.describe "PartyInvitationPolicy", type: :model do
  let(:gm_a) { create(:user, pseudo: "Alice") }
  let(:gm_b) { create(:user, pseudo: "Bastien") }
  let(:player_x) { create(:user, pseudo: "Camille") }
  let(:invitee) { create(:user, pseudo: "Dorian") }
  let(:stranger) { create(:user, pseudo: "Etienne") }
  let(:party_x) { create(:party) }
  let(:party_y) { create(:party) }

  let!(:named_invitation) { create(:party_invitation, party: party_x, creator: gm_a, invited_user: invitee) }
  let!(:code_invitation) { create(:party_invitation, :code, party: party_x, creator: gm_a) }
  let!(:declined_invitation) { create(:party_invitation, :declined, party: party_x, creator: gm_a, invited_user: invitee) }
  let!(:other_invitation) { create(:party_invitation, party: party_y, creator: gm_b, invited_user: stranger) }

  before { create(:party_membership, :player, party: party_x, user: player_x) }

  def policy(user, record) = PartyInvitationPolicy.new(user, record)
  def scope_for(user) = PartyInvitationPolicy::Scope.new(user, PartyInvitation).resolve
  def rights(user, record) = %i[show? create? revoke?].index_with { |right| policy(user, record).public_send(right) }
  def denied = { show?: false, create?: false, revoke?: false }

  it "is the policy Pundit resolves for a PartyInvitation" do
    expect(Pundit.policy!(gm_a, named_invitation)).to be_a(PartyInvitationPolicy)
  end

  describe "the game master of the party" do
    it "sees, creates and revokes the invitations of his party" do
      [ named_invitation, code_invitation, declined_invitation ].each do |invitation|
        expect(rights(gm_a, invitation)).to eq(show?: true, create?: true, revoke?: true)
      end
    end

    it "lists every invitation of his party, and none of another party" do
      expect(scope_for(gm_a).to_a).to contain_exactly(named_invitation, code_invitation, declined_invitation)
    end
  end

  describe "the game master of another party (criterion 1)" do
    it "has no right on the invitations of party X" do
      [ named_invitation, code_invitation ].each { |invitation| expect(rights(gm_b, invitation)).to eq(denied) }
    end

    it "does not list them, and a forged identifier is not found" do
      expect(scope_for(gm_b).to_a).to contain_exactly(other_invitation)
      expect { scope_for(gm_b).find(named_invitation.id) }.to raise_error(ActiveRecord::RecordNotFound)
    end
  end

  describe "a player of the party (criterion 1)" do
    it "has no right on any invitation of the table" do
      [ named_invitation, code_invitation ].each { |invitation| expect(rights(player_x, invitation)).to eq(denied) }
    end

    it "lists nothing, and a forged identifier is not found" do
      expect(scope_for(player_x).to_a).to be_empty
      expect { scope_for(player_x).find(code_invitation.id) }.to raise_error(ActiveRecord::RecordNotFound)
    end
  end

  describe "a visitor (criterion 1)" do
    it "has no right, without raising" do
      expect(rights(nil, named_invitation)).to eq(denied)
    end

    it "lists nothing" do
      expect(scope_for(nil).to_a).to be_empty
    end
  end

  describe "an account unrelated to the party" do
    it "has no right and finds nothing of party X" do
      expect(rights(stranger, named_invitation)).to eq(denied)
      expect(scope_for(stranger).to_a).to contain_exactly(other_invitation)
      expect { scope_for(stranger).find(named_invitation.id) }.to raise_error(ActiveRecord::RecordNotFound)
    end
  end

  describe "the invited account (criterion 5)" do
    it "sees only its own pending nominative invitation" do
      expect(scope_for(invitee).to_a).to contain_exactly(named_invitation)
      expect(policy(invitee, named_invitation).show?).to be(true)
    end

    it "does not see its declined invitation, nor the code invitation of the same party" do
      expect(policy(invitee, declined_invitation).show?).to be(false)
      expect(policy(invitee, code_invitation).show?).to be(false)
    end

    it "can neither create nor revoke invitations of that party" do
      expect(policy(invitee, named_invitation).create?).to be(false)
      expect(policy(invitee, named_invitation).revoke?).to be(false)
    end

    it "does not see the pending invitation of another account" do
      expect(policy(invitee, other_invitation).show?).to be(false)
      expect { scope_for(invitee).find(other_invitation.id) }.to raise_error(ActiveRecord::RecordNotFound)
    end

    it "never exposes the e-mail of the game master or of another member through the visible invitations" do
      json = scope_for(invitee).map { |invitation| invitation.as_json }.to_json

      [ gm_a, player_x, stranger, gm_b, invitee ].each { |user| expect(json).not_to include(user.email) }
    end
  end
end

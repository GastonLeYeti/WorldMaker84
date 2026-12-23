require "rails_helper"

# Acceptance (ticket "Joueurs et invitations"): effects of the revocation of a
# nominative invitation. The contract is at the top of
# spec/support/party_invitation_revocation_helpers.rb.
RSpec.describe "Revoking a nominative invitation: effects", type: :request do
  include AccountsHelpers
  include PartyInvitationHelpers
  include InvitationResponseHelpers
  include PartyInvitationRevocationHelpers

  let(:party) { create(:party, name: "Table A") }
  let!(:game_master) { gm_of(party) }
  let!(:invitee) { create(:user) }
  let!(:invitation) { create(:party_invitation, party: party, creator: game_master, invited_user: invitee) }

  around { |example| with_forgery_protection { example.run } }

  def switch_to(account)
    reset!
    sign_in_through_form(account)
  end

  describe "a pending invitation" do
    before { sign_in_through_form(game_master) }

    it "becomes revoked, answers 204 without a body, and leaves the other invitations pending" do
      other = create(:party_invitation, party: party, creator: game_master)
      code = create(:party_invitation, :code, party: party, creator: game_master)
      revoke_invitation(party, invitation.id)

      expect(response).to have_http_status(:no_content)
      expect(response.body).to be_empty
      expect(invitation.reload).to be_revoked
      expect([ other.reload, code.reload ]).to all(be_pending)
    end

    it "can no longer be accepted by the invitee, who does not become a player" do
      revoke_invitation(party, invitation.id)
      switch_to(invitee)
      accept_invitation(invitation.id)

      expect(response).to have_http_status(:not_found)
      expect(invitation.reload).to be_revoked
      expect(PartyMembership.where(party: party, user: invitee)).to be_empty
    end

    it "disappears from the invitations received by the invitee" do
      revoke_invitation(party, invitation.id)
      switch_to(invitee)
      list_invitations

      expect(response).to have_http_status(:ok)
      expect(listed_invitation_ids).to be_empty
    end

    it "lets the game master invite the same account again" do
      revoke_invitation(party, invitation.id)
      post_invitation(party, invitee.readable_id)

      expect(response).to have_http_status(:created)
      expect(PartyInvitation.pending.where(party: party, invited_user: invitee).count).to eq(1)
    end

    it "holds no seat: the players of the party are the same before and after" do
      create(:party_membership, :player, party: party)

      expect { revoke_invitation(party, invitation.id) }.not_to change { memberships_state }
      expect(invitation.reload).to be_revoked
    end

    it "in HTML, brings the game master back to the party tab with a notice and no e-mail address" do
      revoke_invitation(party, invitation.id, accept: "text/html")

      expect(response).to redirect_to(gm_party_tab_path(party))
      expect(flash[:notice]).to eq(I18n.t("party_invitations.revoked", locale: :fr, raise: true))
      follow_redirect!
      expect(response).to have_http_status(:ok)
      expect(response.body).not_to include(invitee.email)
    end
  end

  describe "an invitation that is no longer pending" do
    before { sign_in_through_form(game_master) }

    def expect_clean_refusal
      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body).to eq("error" => message(:not_pending))
      expect(response.body).not_to include(invitee.email)
    end

    it "refuses an accepted invitation and keeps the player in the party" do
      PartyInvitationResponse.new(invitation: invitation).accept

      expect { revoke_invitation(party, invitation.id) }.not_to change { memberships_state }
      expect_clean_refusal
      expect(invitation.reload).to be_accepted
      expect(party.role_of(invitee)).to eq("player")
    end

    %w[revoked declined].each do |state|
      it "refuses a #{state} invitation and leaves it unchanged" do
        invitation.update!(state: state)

        expect { revoke_invitation(party, invitation.id) }.not_to change { invitations_state }
        expect_clean_refusal
      end
    end

    it "refuses when the invitee accepts while the revocation is being processed" do
      allow_any_instance_of(PartyInvitationPolicy).to receive(:revoke?).and_wrap_original do |original|
        PartyInvitationResponse.new(invitation: PartyInvitation.find(invitation.id)).accept
        original.call
      end
      revoke_invitation(party, invitation.id)

      expect_clean_refusal
      expect(invitation.reload).to be_accepted
      expect(party.role_of(invitee)).to eq("player")
    end
  end
end

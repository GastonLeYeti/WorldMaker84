require "rails_helper"

# Acceptance (ticket "Joueurs et invitations"), criterion 1 applied to the
# revocation: only the game master of the party revokes a nominative
# invitation, and only one of that very party. The contract is at the top of
# spec/support/party_invitation_revocation_helpers.rb.
RSpec.describe "Revoking a nominative invitation: who may revoke", type: :request do
  include AccountsHelpers
  include PartyInvitationHelpers
  include InvitationResponseHelpers
  include PartyInvitationRevocationHelpers

  let(:party) { create(:party, name: "Table A") }
  let(:other_party) { create(:party, name: "Table B") }
  let!(:game_master) { gm_of(party) }
  let!(:player) { player_of(party) }
  let!(:other_table_gm) { gm_of(other_party) }
  let!(:other_table_player) { player_of(other_party) }
  let!(:stranger) { create(:user) }
  let!(:invitee) { create(:user) }
  let!(:invitation) { create(:party_invitation, party: party, creator: game_master, invited_user: invitee) }

  around { |example| with_forgery_protection { example.run } }

  def expect_untouched = expect(invitation.reload).to be_pending

  it "answers a visitor with 401 in JSON and changes nothing" do
    revoke_invitation(party, invitation.id, token: visitor_csrf_token)

    expect(response).to have_http_status(:unauthorized)
    expect_untouched
  end

  it "sends a visitor to the sign-in page in HTML and changes nothing" do
    revoke_invitation(party, invitation.id, token: visitor_csrf_token, accept: "text/html")

    expect(response).to redirect_to("/users/sign_in")
    expect_untouched
  end

  {
    "a stranger" => :stranger,
    "a player of another table" => :other_table_player,
    "the game master of another table" => :other_table_gm,
    "a player of the party" => :player,
    "the invitee, who may decline but not revoke" => :invitee
  }.each do |label, account|
    it "gives #{label} a 404 and changes nothing" do
      sign_in_through_form(public_send(account))
      revoke_invitation(party, invitation.id)

      expect(response).to have_http_status(:not_found)
      expect_untouched
    end
  end

  it "lets the game master of the party revoke (control)" do
    sign_in_through_form(game_master)
    revoke_invitation(party, invitation.id)

    expect(response).to have_http_status(:no_content)
    expect(invitation.reload).to be_revoked
  end

  it "answers an invitation of another party exactly like an unknown one (same 404, same body)" do
    foreign = create(:party_invitation, party: other_party, creator: other_table_gm, invited_user: invitee)
    sign_in_through_form(game_master)
    revoke_invitation(party, foreign.id)
    foreign_response = comparable_response

    revoke_invitation(party, unknown_invitation_id)

    expect(foreign_response.first).to eq(404)
    expect(comparable_response).to eq(foreign_response)
    expect(foreign.reload).to be_pending
  end

  it "gives a 404 for an invitation of another party led by the same game master" do
    second_party = create(:party)
    create(:party_membership, :game_master, party: second_party, user: game_master)
    elsewhere = create(:party_invitation, party: second_party, creator: game_master, invited_user: invitee)
    sign_in_through_form(game_master)
    revoke_invitation(party, elsewhere.id)

    expect(response).to have_http_status(:not_found)
    expect(elsewhere.reload).to be_pending
  end

  it "gives a 404 for the shareable code of the party, which has its own route" do
    code = create(:party_invitation, :code, party: party, creator: game_master)
    sign_in_through_form(game_master)
    revoke_invitation(party, code.id)

    expect(response).to have_http_status(:not_found)
    expect(code.reload).to be_pending
  end

  it "changes nothing without a valid CSRF token, even for the game master" do
    sign_in_through_form(game_master)
    revoke_invitation(party, invitation.id, token: "forged")

    expect(response).not_to have_http_status(:success)
    expect_untouched
  end

  it "refuses the revocation on a closed party, which is read-only (403)" do
    party.update!(status: :ready, closed_at: Time.current)
    sign_in_through_form(game_master)
    revoke_invitation(party, invitation.id)

    expect(response).to have_http_status(:forbidden)
    expect_untouched
  end
end

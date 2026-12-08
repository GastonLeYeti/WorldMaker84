require "rails_helper"

# Acceptance (ticket "Inviter un joueur par son identifiant lisible"),
# criterion 1: only the game master of the party invites. A player of the
# table, a game master of another table, a stranger and a visitor are refused
# even with a forged request, and no invitation is created. The contract is at
# the top of spec/support/party_invitation_helpers.rb.
RSpec.describe "Inviting a player: who may invite", type: :request do
  include AccountsHelpers
  include PartyMembershipHelpers
  include PartyInvitationHelpers

  let(:party) { create(:party, name: "Table A") }
  let(:other_party) { create(:party, name: "Table B") }
  let!(:game_master) { gm_of(party) }
  let!(:player) { player_of(party) }
  let!(:other_table_gm) { gm_of(other_party) }
  let!(:other_table_player) { player_of(other_party) }
  let!(:stranger) { create(:user) }
  let!(:target) { create(:user) }

  around { |example| with_forgery_protection { example.run } }

  # A valid token for an anonymous session, taken from a public page.
  def visitor_csrf_token
    get "/users/sign_in"
    response.body[/name="csrf-token" content="([^"]+)"/, 1]
  end

  def expect_nothing_created = expect(PartyInvitation.count).to eq(0)

  describe "matrix of isolation on the invitation route (anonyme, étranger, joueur d'une autre table, joueur, MJ)" do
    it "sends a visitor to the sign-in page (or 401) and creates nothing" do
      post_invitation(party, target.readable_id, token: visitor_csrf_token)

      expect(response.status == 401 || response.redirect?).to be(true)
      expect_nothing_created
    end

    it "gives a stranger a 404 and creates nothing" do
      sign_in_through_form(stranger)
      post_invitation(party, target.readable_id)

      expect(response).to have_http_status(:not_found)
      expect_nothing_created
    end

    it "gives a player of another table a 404 and creates nothing" do
      sign_in_through_form(other_table_player)
      post_invitation(party, target.readable_id)

      expect(response).to have_http_status(:not_found)
      expect_nothing_created
    end

    it "gives the game master of another table a 404 on this party and creates nothing" do
      sign_in_through_form(other_table_gm)
      post_invitation(party, target.readable_id)

      expect(response).to have_http_status(:not_found)
      expect_nothing_created
    end

    it "refuses a player of the party (404, the table does not reveal its game master's rights) and creates nothing" do
      sign_in_through_form(player)
      post_invitation(party, target.readable_id)

      expect(response).to have_http_status(:not_found)
      expect_nothing_created
    end

    it "lets the game master of the party invite: 201 and one pending nominative invitation" do
      sign_in_through_form(game_master)
      post_invitation(party, target.readable_id)

      expect(response).to have_http_status(:created)
      expect(PartyInvitation.where(party: party, invited_user: target, creator: game_master).count).to eq(1)
      expect(PartyInvitation.last).to be_kind_nominative.and be_pending
    end

    it "answers a party that does not exist exactly like a foreign party (same 404, same body)" do
      sign_in_through_form(stranger)
      post_invitation(party, target.readable_id)
      foreign = [ response.status, response.body.gsub(/csrf-token" content="[^"]+"/, "") ]

      post "/parties/987654321/invitations", params: { party_invitation: { readable_id: target.readable_id } },
                                             headers: { "ACCEPT" => "application/json", "X-CSRF-Token" => page_csrf_token }

      expect(foreign.first).to eq(404)
      expect([ response.status, response.body.gsub(/csrf-token" content="[^"]+"/, "") ]).to eq(foreign)
      expect_nothing_created
    end

    it "ignores a party_id forged in the parameters: the party of the URL is the only one that counts" do
      sign_in_through_form(game_master)
      other_party.update!(name: "Table B")
      post invitations_path(other_party), params: { party_invitation: { readable_id: target.readable_id, party_id: party.id } },
                                          headers: { "ACCEPT" => "application/json", "X-CSRF-Token" => page_csrf_token }

      expect(response).to have_http_status(:not_found)
      expect_nothing_created
    end

    it "ignores a creator_id or a state forged in the parameters" do
      sign_in_through_form(game_master)
      post invitations_path(party),
           params: { party_invitation: { readable_id: target.readable_id, creator_id: stranger.id, state: "accepted",
                                         kind: "code" } },
           headers: { "ACCEPT" => "application/json", "X-CSRF-Token" => page_csrf_token }

      invitation = PartyInvitation.last
      expect(invitation.creator).to eq(game_master)
      expect(invitation).to be_kind_nominative.and be_pending
    end
  end

  describe "CSRF" do
    it "creates nothing without a valid CSRF token, even for the game master" do
      sign_in_through_form(game_master)
      post_invitation(party, target.readable_id, token: "forged")

      expect(response).not_to have_http_status(:created)
      expect_nothing_created
    end
  end
end

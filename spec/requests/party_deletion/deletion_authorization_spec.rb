require "rails_helper"

# Acceptance (ticket "Supprimer une partie en échec"), criteria 1 to 3: only
# the game master deletes; a stranger forging the request gets a 404; a player
# is refused; a visitor is sent to the sign-in page; no valid CSRF token, no
# deletion. In every refusal the party and its memberships are untouched. The
# contract is at the top of spec/support/party_deletion_helpers.rb.
RSpec.describe "Deleting a failed party: who may delete it", type: :request do
  include AccountsHelpers
  include PartyMembershipHelpers
  include PartyDeletionHelpers

  describe "matrix of isolation on the delete route (anonyme, étranger, joueur d'une autre table, joueur, MJ)" do
    it_behaves_like "une ressource cloisonnée à la partie" do
      let(:request_verb) { :post }
      let(:request_format) { :json }
      let(:allowed_roles) { :gm_only }
      let(:party) { create(:party, :failed, name: "Table A") }
      let(:other_party) { create(:party, :failed, name: "Table B") }
      let(:path_for_party) { ->(party) { delete_path(party) } }
      let(:other_party_resource_path) { ->(_party, other) { delete_path(other) } }
      let(:unchanged_data) { -> { [ Party.order(:id).pluck(:id, :status), PartyMembership.order(:id).pluck(:id) ] } }
    end
  end

  describe "refusals leave the party and its memberships untouched" do
    let(:party) { create(:party, :failed) }
    let!(:game_master) { gm_of(party) }
    let!(:player) { player_of(party) }
    let!(:stranger) { create(:user) }

    around { |example| with_forgery_protection { example.run } }

    it "gives a stranger the very same 404 as for a party that does not exist (forged identifier, valid token)" do
      state = stored_state
      sign_in_through_form(stranger)
      post_delete(party)
      foreign = [ response.status, response.body.gsub(/csrf-token" content="[^"]+"/, "") ]

      post "/parties/987654321/delete", headers: { "X-CSRF-Token" => page_csrf_token }

      expect(foreign.first).to eq(404)
      expect([ response.status, response.body.gsub(/csrf-token" content="[^"]+"/, "") ]).to eq(foreign)
      expect(response.body).not_to include(party.name)
      expect(stored_state).to eq(state)
      expect(Party.find(party.id).status).to eq(Party.statuses.fetch("failed"))
    end

    it "refuses a player of the party by authorization (404), even with a valid token" do
      state = stored_state
      sign_in_through_form(player)

      post_delete(party)

      expect(response).to have_http_status(:not_found)
      expect(stored_state).to eq(state)
    end

    it "redirects a visitor to the sign-in page and deletes nothing" do
      state = stored_state
      get "/users/sign_in"
      visitor_token = response.body[/name="csrf-token" content="([^"]+)"/, 1]

      post delete_path(party), headers: { "X-CSRF-Token" => visitor_token }

      expect(response).to redirect_to("/users/sign_in")
      expect(stored_state).to eq(state)
    end

    it "rejects the game master's request without a CSRF token (422) and deletes nothing" do
      state = stored_state
      sign_in_through_form(game_master)

      post delete_path(party)

      expect(response).to have_http_status(:unprocessable_content)
      expect(stored_state).to eq(state)
    end

    it "rejects a forged token and a token of another session, and deletes nothing" do
      state = stored_state
      sign_in_through_form(game_master)
      foreign_token = open_session { |other| other.get "/users/sign_in" }.response.body[/csrf-token" content="([^"]+)"/, 1]

      [ "forged-token", foreign_token ].each do |token|
        post delete_path(party), headers: { "X-CSRF-Token" => token }

        expect(response).to have_http_status(:unprocessable_content)
      end
      expect(stored_state).to eq(state)
    end

    it "does not delete the party on a GET or a PATCH of the route" do
      state = stored_state
      sign_in_through_form(game_master)
      token = page_csrf_token

      get delete_path(party)
      expect(response).to have_http_status(:not_found)
      patch delete_path(party), headers: { "X-CSRF-Token" => token }
      expect(response).to have_http_status(:not_found)

      expect(stored_state).to eq(state)
    end
  end

  describe "the policy" do
    let(:party) { create(:party, :failed) }
    let(:game_master) { gm_of(party) }
    let(:player) { player_of(party) }
    let(:stranger) { create(:user) }

    it "lets only the game master of the very party delete it" do
      expect(PartyPolicy.new(game_master, party).delete_failed?).to be(true)
    end

    it "refuses a player, a stranger, the game master of another party and a visitor" do
      other_gm = gm_of(create(:party, :failed))

      [ player, stranger, other_gm, nil ].each do |account|
        expect(PartyPolicy.new(account, party).delete_failed?).to be(false)
      end
    end
  end
end

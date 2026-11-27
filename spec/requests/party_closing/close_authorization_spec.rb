require "rails_helper"

# Acceptance (ticket "Fermer une partie (MJ uniquement)"), criteria 1 to 3:
# only the game master of the party closes it; a stranger forging the request
# gets a 404; a player is refused; a visitor is sent to the sign-in page; no
# valid CSRF token, no closing. The contract is described at the top of
# spec/support/party_closing_helpers.rb.
RSpec.describe "Closing a party: who may close it", type: :request do
  include AccountsHelpers
  include PartyMembershipHelpers
  include PartyClosingHelpers

  describe "matrix of isolation on the closing route (anonyme, étranger, joueur d'une autre table, joueur, MJ)" do
    it_behaves_like "une ressource cloisonnée à la partie" do
      let(:request_verb) { :post }
      let(:request_format) { :json }
      let(:allowed_roles) { :gm_only }
      # The parties of the matrix are "ready"; the name typed again travels in
      # the query string, a parameter like any other for the server.
      let(:party) { create(:party, :ready, name: "Table A") }
      let(:other_party) { create(:party, :ready, name: "Table B") }
      let(:path_for_party) { ->(party) { "#{close_path(party)}?name_confirmation=#{CGI.escape(party.name)}" } }
      let(:other_party_resource_path) { ->(_party, other) { "#{close_path(other)}?name_confirmation=#{CGI.escape(other.name)}" } }
      let(:unchanged_data) { -> { closed_count } }
    end
  end

  describe "refusals do not close the party" do
    let(:party) { ready_party }
    let!(:game_master) { gm_of(party) }
    let!(:player) { player_of(party) }
    let(:stranger) { create(:user) }
    let(:other_table_player) { create(:user).tap { |user| create(:party_membership, :player, party: create(:party, :ready), user: user) } }

    around { |example| with_forgery_protection { example.run } }

    it "gives a stranger the very same 404 as for a party that does not exist, with a valid token and the exact name" do
      sign_in_through_form(stranger)
      post_close(party, name_confirmation: party.name)
      foreign = [ response.status, response.body.gsub(/csrf-token" content="[^"]+"/, "") ]

      post "/parties/987654321/close", params: { name_confirmation: party.name }, headers: { "X-CSRF-Token" => page_csrf_token }

      expect(foreign.first).to eq(404)
      expect([ response.status, response.body.gsub(/csrf-token" content="[^"]+"/, "") ]).to eq(foreign)
      expect(closed_at_of(party)).to be_nil
    end

    it "refuses a player of the party by authorization (404), even with the exact name and a valid token" do
      sign_in_through_form(player)

      post_close(party, name_confirmation: party.name)

      expect(response).to have_http_status(:not_found)
      expect(closed_at_of(party)).to be_nil
    end

    it "refuses a player of another table by a 404, and closes nothing" do
      sign_in_through_form(other_table_player)

      post_close(party, name_confirmation: party.name)

      expect(response).to have_http_status(:not_found)
      expect(closed_count).to eq(0)
    end

    it "redirects a visitor to the sign-in page and closes nothing" do
      get "/users/sign_in"
      visitor_token = response.body[/name="csrf-token" content="([^"]+)"/, 1]

      post close_path(party), params: { name_confirmation: party.name }, headers: { "X-CSRF-Token" => visitor_token }

      expect(response).to redirect_to("/users/sign_in")
      expect(closed_at_of(party)).to be_nil
    end

    it "rejects the game master's request without a CSRF token (422) and closes nothing" do
      sign_in_through_form(game_master)

      post close_path(party), params: { name_confirmation: party.name }

      expect(response).to have_http_status(:unprocessable_content)
      expect(closed_at_of(party)).to be_nil
    end

    it "rejects a forged CSRF token and a token of another session, and closes nothing" do
      sign_in_through_form(game_master)
      foreign_token = open_session { |other| other.get "/users/sign_in" }.response.body[/csrf-token" content="([^"]+)"/, 1]

      [ "forged-token", foreign_token ].each do |token|
        post close_path(party), params: { name_confirmation: party.name }, headers: { "X-CSRF-Token" => token }

        expect(response).to have_http_status(:unprocessable_content)
      end
      expect(closed_at_of(party)).to be_nil
    end

    it "does not close the party on a GET, whatever the parameters" do
      sign_in_through_form(game_master)

      get close_path(party), params: { name_confirmation: party.name }

      expect(response).to have_http_status(:not_found)
      expect(closed_at_of(party)).to be_nil
    end
  end

  describe "the policy" do
    let(:party) { ready_party }
    let(:game_master) { gm_of(party) }
    let(:player) { player_of(party) }
    let(:stranger) { create(:user) }

    it "lets only the game master of the very party close it" do
      expect(PartyPolicy.new(game_master, party).close?).to be(true)
    end

    it "refuses a player, a stranger, the game master of another party and a visitor" do
      other_gm = gm_of(create(:party, :ready))

      [ player, stranger, other_gm, nil ].each do |account|
        expect(PartyPolicy.new(account, party).close?).to be(false)
      end
    end

    it "reads the role from the membership, never from the account" do
      expect(User.column_names).not_to include("role", "admin", "game_master")
      expect(PartyPolicy.new(game_master, create(:party, :ready)).close?).to be(false)
    end
  end
end

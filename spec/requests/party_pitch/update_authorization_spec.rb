require "rails_helper"

# Acceptance (ticket "Pitch d'une partie"), criteria 1 and 2: only the game
# master changes the pitch; a stranger forging the request gets a 404; a player
# is refused; a visitor is sent to the sign-in page; no valid CSRF token, no
# change; forged extra parameters change nothing but the pitch. The contract is
# described at the top of spec/support/party_pitch_helpers.rb.
RSpec.describe "Pitch of a party: who may change it", type: :request do
  include AccountsHelpers
  include PartyMembershipHelpers
  include PartyPitchHelpers

  describe "matrix of isolation on the update route (anonyme, étranger, joueur d'une autre table, joueur, MJ)" do
    it_behaves_like "une ressource cloisonnée à la partie" do
      let(:request_verb) { :patch }
      let(:request_format) { :json }
      let(:allowed_roles) { :gm_only }
      let(:party) { create(:party, :ready, name: "Table A") }
      let(:other_party) { create(:party, :ready, name: "Table B") }
      let(:new_pitch) { CGI.escape("Pitch du MJ") }
      let(:path_for_party) { ->(party) { "#{pitch_path(party)}?party%5Bpitch%5D=#{new_pitch}" } }
      let(:other_party_resource_path) { ->(_party, other) { "#{pitch_path(other)}?party%5Bpitch%5D=#{new_pitch}" } }
      let(:unchanged_data) { -> { Party.order(:id).pluck(:id, :pitch) } }
    end
  end

  describe "matrix of isolation on the edit page (read of the pitch)" do
    it_behaves_like "une ressource cloisonnée à la partie" do
      let(:request_verb) { :get }
      let(:allowed_roles) { :gm_only }
      let(:path_for_party) { ->(party) { "#{pitch_path(party)}/edit" } }
      let(:other_party_resource_path) { ->(_party, other) { "#{pitch_path(other)}/edit" } }
    end
  end

  describe "refusals do not change the pitch" do
    let(:party) { ready_party }
    let!(:game_master) { gm_of(party) }
    let!(:player) { player_of(party) }
    let(:stranger) { create(:user) }

    around { |example| with_forgery_protection { example.run } }

    it "gives a stranger the very same 404 as for a party that does not exist, and the pitch is unchanged" do
      sign_in_through_form(stranger)
      patch_pitch(party, party: { pitch: "Piraté" })
      foreign = [ response.status, response.body.gsub(/csrf-token" content="[^"]+"/, "") ]

      patch "/parties/987654321/pitch", params: { party: { pitch: "Piraté" } }, headers: { "X-CSRF-Token" => page_csrf_token }

      expect(foreign.first).to eq(404)
      expect([ response.status, response.body.gsub(/csrf-token" content="[^"]+"/, "") ]).to eq(foreign)
      expect(response.body).not_to include(party.name)
      expect(pitch_of(party)).to eq(PartyPitchHelpers::PITCH)
    end

    it "refuses a player of the party by authorization (404), even with a valid token" do
      sign_in_through_form(player)

      patch_pitch(party, party: { pitch: "Piraté" })

      expect(response).to have_http_status(:not_found)
      expect(pitch_of(party)).to eq(PartyPitchHelpers::PITCH)
    end

    it "redirects a visitor to the sign-in page and the pitch is unchanged" do
      get "/users/sign_in"
      visitor_token = response.body[/name="csrf-token" content="([^"]+)"/, 1]

      patch pitch_path(party), params: { party: { pitch: "Piraté" } }, headers: { "X-CSRF-Token" => visitor_token }

      expect(response).to redirect_to("/users/sign_in")
      expect(pitch_of(party)).to eq(PartyPitchHelpers::PITCH)
    end

    it "does not change the pitch on a GET, whatever the parameters" do
      sign_in_through_form(game_master)

      get pitch_path(party), params: { party: { pitch: "Piraté" } }

      expect(response).to have_http_status(:not_found)
      expect(pitch_of(party)).to eq(PartyPitchHelpers::PITCH)
    end
  end

  describe "CSRF protection (forgery protection enabled)" do
    let(:party) { ready_party }
    let!(:game_master) { gm_of(party) }

    around { |example| with_forgery_protection { example.run } }

    it "rejects the game master's request without a CSRF token (422) and changes nothing" do
      sign_in_through_form(game_master)

      patch pitch_path(party), params: { party: { pitch: "Sans jeton" } }

      expect(response).to have_http_status(:unprocessable_content)
      expect(pitch_of(party)).to eq(PartyPitchHelpers::PITCH)
    end

    it "rejects a forged token and a token of another session, and changes nothing" do
      sign_in_through_form(game_master)
      foreign_token = open_session { |other| other.get "/users/sign_in" }.response.body[/csrf-token" content="([^"]+)"/, 1]

      [ "forged-token", foreign_token ].each do |token|
        patch pitch_path(party), params: { party: { pitch: "Jeton faux" } }, headers: { "X-CSRF-Token" => token }

        expect(response).to have_http_status(:unprocessable_content)
      end
      expect(pitch_of(party)).to eq(PartyPitchHelpers::PITCH)
    end

    it "changes only the pitch when status, bible and universe_id are forged in the request (valid token)" do
      sign_in_through_form(game_master)
      before = untouched_attributes(party)

      patch_pitch(party, party: { pitch: "Pitch légitime", status: "failed", bible: "Bible piratée", universe_id: 999 },
                         status: "failed", bible: "Bible piratée", universe_id: 999)

      expect(response.status).to be < 500
      expect(pitch_of(party)).to eq("Pitch légitime")
      expect(untouched_attributes(party)).to eq(before)
      expect(Party.find(party.id).status).to eq(Party.statuses.fetch("ready"))
    end
  end
end

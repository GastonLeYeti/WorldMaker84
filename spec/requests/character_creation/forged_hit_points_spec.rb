require "rails_helper"

# Acceptance spec for Trello Ll4LUP4e (max hit points computed server side),
# criterion 1: a forged hit point value sent with the sheet is ignored.
#
# Contract: `POST /parties/:party_id/characters` (JSON, see
# character_creation_spec.rb) keeps answering 201 when unknown hit point
# parameters are added; the saved sheet reads `Character#max_hit_points`
# computed by the server. If the response exposes a hit point value, it is the
# computed one.
RSpec.describe "Forged hit points on sheet creation", type: :request do
  include AccountsHelpers
  include PartyMembershipHelpers

  let(:party) { create(:party, :ready) }
  let!(:player) { create_account.tap { |account| join(party, account, player_role) } }
  let!(:race) { create(:race, universe: party.universe) }
  let!(:job) { create(:job, universe: party.universe, hit_die: "d8") }
  let!(:bonus) { create(:skill, name: "Climbing") }
  # Final Constitution 12: expected max hit points 8 + 2 x 1 = 10.
  let(:points) { { strength: 2, dexterity: 2, constitution: 2, intelligence: 0, wisdom: 0, charisma: 0 } }
  let(:forged) { 999 }

  def forged_params
    { name: "Aldra", race_id: race.id, job_id: job.id, bonus_skill_id: bonus.id,
      points: points.merge(hit_points: forged, max_hit_points: forged),
      hit_points: forged, max_hit_points: forged, hp: forged,
      character: { hit_points: forged, max_hit_points: forged } }
  end

  # Every hit point value found in the JSON response, whatever its key.
  def hit_point_values(node)
    case node
    when Hash then node.flat_map { |key, value| (key.to_s.match?(/hit_points|\Ahp\z/) ? [ value ] : []) + hit_point_values(value) }
    when Array then node.flat_map { |value| hit_point_values(value) }
    else []
    end
  end

  describe "criterion 1: une valeur de PV envoyée avec la fiche (paramètre forgé) est ignorée ; les PV relus sont ceux calculés par le serveur" do
    before { sign_in_via_form(email: player.email) }

    it "saves the sheet and reads back the server-computed max hit points (10), never the forged 999" do
      expect { post "/parties/#{party.id}/characters", params: forged_params, as: :json }
        .to change(Character, :count).by(1)
      expect(response).to have_http_status(:created)

      character = Character.find_by!(party: party, user: player)
      expect(character.max_hit_points).to eq(10)
    end

    it "never echoes the forged value in the response" do
      post "/parties/#{party.id}/characters", params: forged_params, as: :json

      expect(response).to have_http_status(:created)
      expect(hit_point_values(response.parsed_body)).to all(eq(10))
    end
  end
end

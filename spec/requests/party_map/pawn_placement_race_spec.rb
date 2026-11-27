require "rails_helper"

# Acceptance (Trello qqNlRdYo "Intégrité des pions"), criteria 4 and 6 over
# HTTP: the routes that call TokenPosition.place_initial! (creation of a
# sheet) and TokenPosition.place_missing! (save of the map). Contract at the
# top of spec/support/token_cell_race_helpers.rb.
RSpec.describe "Initial pawn placement under a concurrent write of the same cell", :token_cell_race, type: :request do
  include AccountsHelpers
  include PartyMembershipHelpers

  let(:party) { create(:party, :ready, name: "Table A") }
  let!(:game_master) { create_account(1).tap { |account| join(party, account, gm_role) } }

  def expect_json_refusal
    expect(response).to have_http_status(:unprocessable_content)
    expect(response.media_type).to eq("application/json")
    expect(response.parsed_body["errors"]).to be_an(Array).and(be_present)
  end

  describe "critère 4 (place_missing!) : Étant donné une case occupée par un pion, Quand l'enregistrement de la carte " \
           "pose les pions en concurrence, Alors la réponse est un 422 (jamais un 500 ni un 409) et ni la carte ni " \
           "aucun pion partiel ne sont conservés" do
    # Two sheets created before any map, so without a pawn.
    let!(:sheets) do
      [ 10, 11 ].map do |index|
        account = create_account(index).tap { |user| join(party, user, player_role) }
        create(:character, party: party, user: account)
      end
    end

    before { sign_in_via_form(email: game_master.email) }

    def save_open_map
      post "/parties/#{party.id}/map",
           params: { mode: "generated", width: 6, height: 4, ambiance: "forest", cities: 0, density: 0, seed: 1 },
           headers: { "ACCEPT" => "application/json" }
    end

    it "answers 422 when a rival takes the cell of the second pawn, and keeps neither the map nor any pawn" do
      rival = rival_takes_cell_after_validation { |record| record.new_record? && record.character_id == sheets.last.id }
      save_open_map

      expect(rival[:fired]).to be(true)
      expect_json_refusal
      expect(MapState.where(party_id: party.id)).not_to exist
      expect(TokenPosition.where(character_id: sheets.map(&:id))).not_to exist
      expect(duplicate_cells).to be_empty
    end
  end

  describe "critère 4 (place_initial!) : Étant donné une case occupée par un pion, Quand la création d'une fiche pose " \
           "son pion en concurrence, Alors la réponse est un 422 (jamais un 500) et aucun pion partiel n'est conservé" do
    let!(:race) { create(:race, universe: party.universe) }
    let!(:job) { create(:job, universe: party.universe) }
    let!(:bonus) { create(:skill, name: "Climbing") }
    let!(:map) { create(:map_state, party: party, width: 6, height: 4, start_points: [ [ 2, 1 ] ]) }
    let(:params) do
      { name: "Ysolde", race_id: race.id, job_id: job.id, bonus_skill_id: bonus.id,
        points: { strength: 2, dexterity: 2, constitution: 2, intelligence: 0, wisdom: 0, charisma: 0 } }
    end
    let!(:player) { create_account(20).tap { |user| join(party, user, player_role) } }

    before { sign_in_via_form(email: player.email) }

    it "answers 422 when a rival takes the start point between the validation and the write of the pawn" do
      rival = rival_takes_cell_after_validation { |record| record.new_record? && record.map_state_id == map.id }
      post "/parties/#{party.id}/characters", params: params, as: :json

      expect(rival[:fired]).to be(true)
      expect(response).to have_http_status(:unprocessable_content)
      expect(TokenPosition.where(character_id: Character.where(user_id: player.id).select(:id))).not_to exist
      expect(duplicate_cells).to be_empty
    end
  end

  describe "critère 6 : Étant donné des cas valides existants, Quand une fiche sans pion reçoit son pion, Alors le pion " \
           "est posé au point de départ ou sur la case libre la plus proche, comme avant ce ticket" do
    let!(:sheets) do
      [ 30, 31 ].map do |index|
        account = create_account(index).tap { |user| join(party, user, player_role) }
        create(:character, party: party, user: account)
      end
    end

    before { sign_in_via_form(email: game_master.email) }

    it "places the first sheet on the start point and the second on the nearest free cell" do
      post "/parties/#{party.id}/map",
           params: { mode: "generated", width: 6, height: 4, ambiance: "forest", cities: 0, density: 0, seed: 1 },
           headers: { "ACCEPT" => "application/json" }

      expect(response).to have_http_status(:created)
      map = MapState.find_by!(party_id: party.id)
      start = map.start_points.first
      cells = TokenPosition.where(map_state: map).order(:character_id).pluck(:x, :y)
      expect(cells.first).to eq(start)
      expect(cells.last).to eq(Pawns::NearestFreeCell.call(cells: map.cells, start: start, taken: [ start ]))
      expect(duplicate_cells).to be_empty
    end
  end
end

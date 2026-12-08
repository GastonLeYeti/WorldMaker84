require "rails_helper"

RSpec::Matchers.define_negated_matcher :not_change, :change unless RSpec::Matchers.method_defined?(:not_change)

# Acceptance specs for Trello 73d5YNFw « Placement initial des pions à
# l'enregistrement de la carte (fiches sans pion) ».
#
# Contract fixed by the acceptance specs (the ticket leaves the names free):
# - the save of the principal map (`POST /parties/:party_id/map`, ani4jf9Y)
#   gives a pawn (TokenPosition) to every Character of the party that has none,
#   in the same transaction, when the saved map has a start point: on the start
#   point, or on the nearest free non-wall cell (Pawns::NearestFreeCell
#   contract: squared Euclidean distance, ties by row then column).
# - the service is `TokenPosition.place_missing!(map_state)` (also called by
#   the start point editor, VFfj8NtG); see spec/models/token_position_place_missing_spec.rb.
# - a sheet that cannot be placed: 422 JSON `{ "errors" => [...] }` containing
#   `I18n.t("parties.map.errors.no_free_cell")` (config/locales/fr.yml, asks the
#   game master to free some room); no map and no pawn written.
# - the placement does not depend on the publication of the map: a freshly
#   saved map is not published, and its pawns are placed anyway.
#
# A pawn can only exist on a saved map and a party has a single principal map,
# so at save time the start point can only be taken by a pawn placed in the
# same save: "point de départ occupé" is reached with several sheets.
RSpec.describe "Initial pawn placement when the game master saves the map of the party", type: :request do
  include AccountsHelpers
  include PartyMembershipHelpers

  let(:json_headers) { { "ACCEPT" => "application/json" } }
  let(:party) { create(:party, :ready, name: "Table A") }
  let(:other_party) { create(:party, :ready, name: "Table B") }
  let!(:game_master) { create_account(1).tap { |account| join(party, account, gm_role) } }

  # Sheets of +count+ distinct players of +target+, created before any map (so
  # without a pawn).
  def sheets_without_pawn(count, target: party, first_index: 10)
    Array.new(count) do |offset|
      account = create_account(first_index + offset).tap { |user| join(target, user, player_role) }
      create(:character, party: target, user: account)
    end
  end

  def save_map(params, target = party)
    post "/parties/#{target.id}/map", params: params, headers: json_headers
  end

  # Generated map with no wall (density 0) and no city: every cell is free.
  def save_open_generated(width:, height:, seed: 1)
    save_map(mode: "generated", width: width, height: height, ambiance: "forest", cities: 0, density: 0, seed: seed)
  end

  def pawn_cells(map) = TokenPosition.where(map_state: map).pluck(:x, :y)

  def pawn_snapshot = TokenPosition.order(:id).pluck(:id, :map_state_id, :character_id, :x, :y, :updated_at)

  def expect_free_room_error
    expect(response).to have_http_status(:unprocessable_content)
    expect(response.media_type).to eq("application/json")
    message = I18n.t("parties.map.errors.no_free_cell", default: nil)
    expect(message).to be_a(String).and(match(/place/i)), "missing French message parties.map.errors.no_free_cell"
    expect(response.parsed_body["errors"]).to include(message)
  end

  # Independent ranking of the free cells: non-wall, squared distance to the
  # start, then row, then column.
  def ranked_free_cells(cells, start)
    free = cells.each_with_index.flat_map do |row, y|
      row.each_with_index.filter_map { |kind, x| [ x, y ] unless kind == "wall" }
    end
    free.sort_by { |x, y| [ (x - start[0])**2 + (y - start[1])**2, y, x ] }
  end

  before { sign_in_via_form(email: game_master.email) }

  describe "Étant donné une fiche d'une autre partie, sans pion / Quand la carte de la partie courante est enregistrée / " \
           "Alors aucun pion de l'autre partie n'est créé ni déplacé, et aucun pion n'apparaît dans l'autre partie" do
    let!(:other_sheet_without_pawn) { sheets_without_pawn(1, target: other_party, first_index: 30).first }
    let!(:other_map) { create(:map_state, party: other_party, start_points: [ [ 0, 0 ] ]) }
    let!(:other_sheet_with_pawn) { sheets_without_pawn(1, target: other_party, first_index: 40).first }
    let!(:own_sheets) { sheets_without_pawn(2) }

    it "leaves the pawns of the other party untouched and gives none to its sheet without pawn" do
      expect(other_sheet_with_pawn.reload.token_position).to be_present
      before_save = pawn_snapshot.select { |row| row[1] == other_map.id }

      save_open_generated(width: 4, height: 3)

      expect(response).to have_http_status(:created)
      expect(pawn_snapshot.select { |row| row[1] == other_map.id }).to eq(before_save)
      expect(TokenPosition.where(character: other_sheet_without_pawn)).not_to exist
    end

    it "places on the saved map the sheets of the current party only" do
      save_open_generated(width: 4, height: 3)

      map = party.reload.map_state
      expect(TokenPosition.where(map_state: map).pluck(:character_id)).to match_array(own_sheets.map(&:id))
      expect(TokenPosition.where(map_state: map).where(character: [ other_sheet_without_pawn, other_sheet_with_pawn ])).not_to exist
    end
  end

  describe "Étant donné une carte dont le point de départ est occupé et une fiche sans pion pour laquelle aucune case " \
           "praticable n'est libre / Quand le MJ envoie l'enregistrement de la carte / Alors la carte n'est pas " \
           "enregistrée, la réponse est une erreur de validation dont le message (config/locales/fr.yml) demande au " \
           "MJ de libérer de la place, et aucune fiche de la partie ne reçoit de pion" do
    let!(:sheets) { sheets_without_pawn(2) }

    it "refuses the save of a single-cell map for two sheets, with the French message, and writes nothing" do
      expect { save_open_generated(width: 1, height: 1) }
        .to not_change(MapState, :count).and not_change(TokenPosition, :count)

      expect_free_room_error
      expect(party.reload.map_state).to be_nil
      sheets.each { |sheet| expect(TokenPosition.where(character: sheet)).not_to exist }
    end
  end

  describe "Étant donné une fiche qui a déjà un pion / Quand le placement initial de la partie s'exécute une seconde " \
           "fois / Alors son pion ne change pas de case et aucun second pion n'est créé pour ce personnage" do
    let!(:sheets) { sheets_without_pawn(2) }

    it "keeps the pawns placed by the save where they are when the placement runs again" do
      save_open_generated(width: 4, height: 3)
      expect(response).to have_http_status(:created)
      map = party.reload.map_state
      before_rerun = pawn_snapshot

      TokenPosition.place_missing!(map)

      expect(pawn_snapshot).to eq(before_rerun)
      sheets.each { |sheet| expect(TokenPosition.where(character: sheet).count).to eq(1) }
    end
  end

  describe "Étant donné une fiche sans pion et un point de départ occupé, avec deux cases libres à distances " \
           "différentes du point de départ / Quand la carte de la partie est enregistrée / Alors le pion est posé sur " \
           "la case libre la plus proche, jamais sur un mur ni sur une case occupée" do
    # Fixed seed: a 6 x 5 forest with walls next to the start point.
    let(:generation) { { width: 6, height: 5, ambiance: "forest", cities: 0, density: 40, seed: 7 } }
    let(:drawn) { MapGen::Generator.call(**generation) }
    let!(:sheets) { sheets_without_pawn(4) }

    it "puts the pawns on the start point, then on the nearest free cells, skipping walls and taken cells" do
      start = drawn.start_points.first
      ranked = ranked_free_cells(drawn.cells, start)
      expected = ranked.first(sheets.size)
      farthest = expected.map { |x, y| (x - start[0])**2 + (y - start[1])**2 }.max
      walls_closer = drawn.cells.each_with_index.flat_map do |row, y|
        row.each_with_index.filter_map { |kind, x| [ x, y ] if kind == "wall" && (x - start[0])**2 + (y - start[1])**2 < farthest }
      end
      expect(walls_closer).not_to be_empty, "fixture: a wall must lie nearer than the farthest expected pawn"
      expect(ranked[sheets.size]).to be_present, "fixture: a farther free cell must remain unused"

      save_map(generation.merge(mode: "generated"))

      expect(response).to have_http_status(:created)
      map = party.reload.map_state
      cells = pawn_cells(map)
      expect(cells).to match_array(expected)
      expect(cells.uniq.size).to eq(sheets.size)
      cells.each { |x, y| expect(map.cells[y][x]).not_to eq("wall") }
    end
  end

  describe "Étant donné une fiche sans pion et un point de départ libre / Quand la carte de la partie est enregistrée / " \
           "Alors le pion de la fiche est posé sur le point de départ" do
    let!(:sheet) { sheets_without_pawn(1).first }

    it "puts the pawn of the sheet on the start point of the saved map" do
      save_open_generated(width: 5, height: 4, seed: 99)

      expect(response).to have_http_status(:created)
      map = party.reload.map_state
      expect(map.start_points.first).to be_present
      pawn = TokenPosition.find_by(character: sheet)
      expect(pawn).to be_present
      expect(pawn.map_state_id).to eq(map.id)
      expect([ pawn.x, pawn.y ]).to eq(map.start_points.first)
    end

    it "places the pawn on a map that is not published (the placement ignores the publication)" do
      save_open_generated(width: 5, height: 4, seed: 99)

      map = party.reload.map_state
      expect(map.published_at).to be_nil if map.has_attribute?(:published_at)
      expect(TokenPosition.where(character: sheet, map_state: map)).to exist
    end

    it "ignores pawn positions forged in the request" do
      save_map(mode: "generated", width: 5, height: 4, ambiance: "forest", cities: 0, density: 0, seed: 99,
               token_positions: [ { character_id: sheet.id, x: 4, y: 3 } ], x: 4, y: 3)

      map = party.reload.map_state
      expect(TokenPosition.where(character: sheet).pluck(:x, :y)).to eq([ map.start_points.first ])
    end
  end

  describe "Étant donné une carte dont le point de départ est occupé, deux fiches sans pion et une case libre pour la " \
           "première seulement / Quand le MJ envoie l'enregistrement de la carte / Alors la carte n'est pas " \
           "enregistrée et aucun pion n'est créé, pas même pour la première fiche (vérifié en base)" do
    # Two cells: the first sheet takes the start point, the second the only
    # other cell, the third has no room.
    let!(:sheets) { sheets_without_pawn(3) }

    it "refuses the whole save and creates no pawn at all" do
      expect { save_open_generated(width: 2, height: 1) }
        .to not_change(MapState, :count).and not_change(TokenPosition, :count)

      expect_free_room_error
      expect(MapState.where(party: party)).not_to exist
      expect(TokenPosition.where(character_id: sheets.map(&:id))).not_to exist
    end
  end

  describe "Étant donné une carte sans point de départ et une fiche sans pion / Quand le MJ envoie l'enregistrement de " \
           "la carte / Alors l'enregistrement réussit, aucun pion n'est créé, et la fiche reste sans pion jusqu'à la " \
           "pose du point de départ" do
    let!(:sheet) { sheets_without_pawn(1).first }

    it "saves the empty grid (no start point) and creates no pawn" do
      expect { save_map(mode: "empty", width: 6, height: 4) }.not_to change(TokenPosition, :count)

      expect(response).to have_http_status(:created)
      map = party.reload.map_state
      expect(map.start_points).to eq([])
      expect(sheet.reload.token_position).to be_nil
    end
  end

  describe "cloisonnement: a forged save by someone else than the game master places no pawn" do
    let!(:sheets) { sheets_without_pawn(1) }
    let!(:player) { create_account(50).tap { |account| join(party, account, player_role) } }
    let!(:other_table_game_master) { create_account(51).tap { |account| join(other_party, account, gm_role) } }

    it "answers 404 to a joueur of the party and to the MJ d'une autre table, and writes no pawn" do
      [ player, other_table_game_master ].each do |intruder|
        delete "/users/sign_out"
        sign_in_via_form(email: intruder.email)

        expect { save_open_generated(width: 4, height: 3) }.not_to change(TokenPosition, :count)
        expect(response).to have_http_status(:not_found)
      end
    end
  end
end

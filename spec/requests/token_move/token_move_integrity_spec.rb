require "rails_helper"
require "json"

# Acceptance (Trello qqNlRdYo "Intégrité des pions"), criteria 1, 2, 3 and 6
# on the move route. Contracts: spec/support/token_cell_race_helpers.rb and
# spec/support/token_move_helpers.rb.
RSpec.describe "Moving a pawn: one pawn per cell and malformed coordinates", :token_move, :token_cell_race,
               type: :request do
  include AccountsHelpers

  let(:party) { create(:party, :ready, name: "Table A") }
  let!(:game_master) { gm_of_party(party) }
  let!(:player_a) { player_of_party(party) }
  let!(:player_b) { player_of_party(party) }
  let!(:map) { move_map_for(party) }
  let!(:pawn_a) { pawn_of(player_a, map, x: 0, y: 0) }
  let!(:pawn_b) { pawn_of(player_b, map, x: 2, y: 0) }

  around { |example| with_forgery_protection { example.run } }

  # Sends a raw JSON body, so that strings, null, arrays and objects reach the controller as such.
  def patch_raw_move(token_id, body)
    token = session_csrf_token
    clear_broadcasts
    patch move_path(party, token_id), params: body.to_json,
                                      headers: { "CONTENT_TYPE" => "application/json", "ACCEPT" => "application/json",
                                                 "X-CSRF-Token" => token }
  end

  def expect_json_refusal
    expect(response).to have_http_status(:unprocessable_content)
    expect(response.media_type).to eq("application/json")
    errors = response.parsed_body["errors"]
    expect(errors).to be_an(Array).and(be_present)
    expect(errors).to all(be_a(String).and(be_present))
  end

  describe "critère 1 : Étant donné deux pions d'une même carte et une case libre, Quand deux écritures " \
           "concurrentes visent cette case, Alors la requête perdante reçoit un 422 (jamais un 500) et aucun doublon " \
           "(map_state_id, x, y) n'existe" do
    before { sign_in_through_form(game_master) }

    it "answers the losing move with a 422 JSON error, never a 500" do
      rival = rival_takes_cell_after_validation { |record| record.id == pawn_a.id }
      patch_move(party, pawn_a.id, x: 0, y: 2)

      expect(rival[:fired]).to be(true)
      expect_json_refusal
    end

    it "keeps the losing pawn on its cell and leaves no duplicate cell" do
      rival_takes_cell_after_validation { |record| record.id == pawn_a.id }
      patch_move(party, pawn_a.id, x: 0, y: 2)

      expect(cell_of(pawn_a)).to eq([ 0, 0 ])
      expect(TokenPosition.where(map_state_id: map.id, x: 0, y: 2).count).to be <= 1
      expect(duplicate_cells).to be_empty
    end

    it "broadcasts nothing for the losing move" do
      rival_takes_cell_after_validation { |record| record.id == pawn_a.id }
      patch_move(party, pawn_a.id, x: 0, y: 2)

      expect(all_broadcasts).to be_empty
    end
  end

  describe "critère 2 : Étant donné un joueur propriétaire de son pion, Quand il envoie une coordonnée « 08 » (zéro " \
           "en tête) en x ou en y, Alors la réponse est un 422 avec un message d'erreur, jamais un 500, et le pion " \
           "ne bouge pas" do
    before { sign_in_through_form(player_a) }

    it "refuses x = \"08\" with a 422 and an error message, the pawn stays on its cell" do
      patch_raw_move(pawn_a.id, { x: "08", y: 2 })

      expect_json_refusal
      expect(cell_of(pawn_a)).to eq([ 0, 0 ])
    end

    it "refuses y = \"08\" with a 422 and an error message, the pawn stays on its cell" do
      patch_raw_move(pawn_a.id, { x: 0, y: "08" })

      expect_json_refusal
      expect(cell_of(pawn_a)).to eq([ 0, 0 ])
    end

    it "refuses \"00\" and \"02\", leading zeros on a cell inside the grid, the pawn stays on its cell" do
      patch_raw_move(pawn_a.id, { x: "00", y: "02" })

      expect_json_refusal
      expect(cell_of(pawn_a)).to eq([ 0, 0 ])
    end

    it "broadcasts nothing when the coordinate has a leading zero" do
      patch_raw_move(pawn_a.id, { x: "08", y: "08" })

      expect(all_broadcasts).to be_empty
    end
  end

  describe "critère 3 : Étant donné un MJ de la partie, Quand il envoie une coordonnée non entière (« 1.5 », « abc », " \
           "valeur vide, tableau ou objet), Alors la réponse est un 422, jamais un 500, et aucun message n'est diffusé " \
           "sur le canal de la partie" do
    before { sign_in_through_form(game_master) }

    { "the string \"1.5\"" => "1.5", "the number 1.5" => 1.5, "\"abc\"" => "abc", "an empty string" => "",
      "null" => nil, "an array" => [ 1 ], "an object" => { "value" => 1 } }.each do |label, value|
      it "refuses #{label} in x with a 422, without moving nor broadcasting" do
        patch_raw_move(pawn_b.id, { x: value, y: 2 })

        expect_json_refusal
        expect(cell_of(pawn_b)).to eq([ 2, 0 ])
        expect(all_broadcasts).to be_empty
      end

      it "refuses #{label} in y with a 422, without moving nor broadcasting" do
        patch_raw_move(pawn_b.id, { x: 0, y: value })

        expect_json_refusal
        expect(cell_of(pawn_b)).to eq([ 2, 0 ])
        expect(all_broadcasts).to be_empty
      end
    end

    it "refuses a missing coordinate with a 422, without moving nor broadcasting" do
      patch_raw_move(pawn_b.id, { x: 0 })

      expect_json_refusal
      expect(cell_of(pawn_b)).to eq([ 2, 0 ])
      expect(all_broadcasts).to be_empty
    end
  end

  describe "critère 6 : Étant donné des cas valides existants, Quand un pion est déplacé vers une case libre " \
           "praticable, Alors la réponse 200 et le message « token_moved » sont inchangés" do
    it "moves the pawn of its owner to a free cell (integer JSON) with a 200 and token_moved on both streams" do
      # Online, the player keeps his own pawn in sight through the fog of war.
      PartyPresence.register(party_id: party.id, kind: "party", user_id: player_a.id)
      sign_in_through_form(player_a)
      patch_move(party, pawn_a.id, x: 0, y: 2)

      expect(response).to have_http_status(:ok)
      expect(cell_of(pawn_a)).to eq([ 0, 2 ])
      expected = { "event" => "token_moved", "token_id" => pawn_a.id, "x" => 0, "y" => 2 }
      expect(move_messages(gm_stream_of(party))).to contain_exactly(include(expected))
      expect(move_messages(table_stream_of(party))).to contain_exactly(include(expected))
    end

    it "still accepts plain decimal strings (\"4\", \"2\") from the game master" do
      sign_in_through_form(game_master)
      patch_raw_move(pawn_b.id, { x: "4", y: "2" })

      expect(response).to have_http_status(:ok)
      expect(cell_of(pawn_b)).to eq([ 4, 2 ])
    end

    it "still accepts the coordinate 0" do
      sign_in_through_form(game_master)
      patch_raw_move(pawn_b.id, { x: 0, y: 1 })

      expect(response).to have_http_status(:ok)
      expect(cell_of(pawn_b)).to eq([ 0, 1 ])
    end
  end
end

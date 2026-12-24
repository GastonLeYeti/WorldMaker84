require "rails_helper"

# Acceptance (tactical combat), "Cases accessibles": cells the current
# participant reaches with the cells left, computed by the server, on what the
# player knows; no answer betrays a hidden creature or an unseen wall.
# Contract: spec/support/tactical_combat_helpers.rb.
RSpec.describe "Reachable cells", :combat, type: :request do
  include AccountsHelpers

  around { |example| with_forgery_protection { example.run } }

  let(:scene) { combat_scene }
  let(:party) { scene[:party] }
  let(:alia_pawn) { scene[:alia].token_position }

  before { fix_initiative_die }

  # Alia's turn, her player signed in; +online+ players feed the shared vision.
  def alia_turn(online: %i[alia_user], creature_tokens: [])
    online.each { |key| go_online(party, scene[key]) }
    start_until_alia(scene, creature_tokens: creature_tokens)
    sign_in_through_form(scene[:alia_user])
  end

  def cells_of(account)
    sign_in_through_form(account)
    read_json(reachable_cells_path(party))["cells"]
  end

  def movement_used = participant_of(party, scene[:alia]).movement_used

  describe "on the open side of the map (12 x 8, wall along x = 6)" do
    before do
      far_sighted(scene[:alia])
      alia_turn
    end

    it "gives every free cell within 6, neither wall, nor occupied cell, nor anything beyond the wall" do
      answer = read_json(reachable_cells_path(party))

      expect(answer.keys).to eq([ "cells" ])
      expect(answer["cells"]).to match_array(rectangle(0..5, 0..7) - [ [ 1, 1 ], [ 2, 2 ], [ 3, 1 ] ])
    end

    it "gives only what the cells left allow, then nothing" do
      participant_of(party, scene[:alia]).update_columns(movement_used: 5)
      expect(read_json(reachable_cells_path(party))["cells"]).to match_array(rectangle(0..2, 0..2) - [ [ 1, 1 ], [ 2, 2 ] ])

      participant_of(party, scene[:alia]).update_columns(movement_used: 6)
      expect(read_json(reachable_cells_path(party))["cells"]).to eq([])
    end

    it "answers one and the same refusal for every impossible move, which changes and broadcasts nothing" do
      participant_of(party, scene[:alia]).update_columns(movement_used: 3)
      clear_broadcasts
      answers = { wall: [ 6, 1 ], occupied: [ 2, 2 ], unseen: [ 8, 1 ], too_far: [ 1, 7 ] }.transform_values do |cell|
        move_pawn(party, alia_pawn, cell)
        [ response.status, response.parsed_body ]
      end

      expect(answers.values).to all(eq([ 422, impossible_move ]))
      expect([ cell_of(alia_pawn), movement_used ]).to eq([ [ 1, 1 ], 3 ])
      expect(all_messages(scene)).to be_empty
    end
  end

  describe "in a corridor" do
    it "crosses an ally without stopping on him and is stopped by an opponent in sight" do
      draw_scene(scene, "########", "#.AB..W.", "########")
      far_sighted(scene[:alia])
      alia_turn

      expect(read_json(reachable_cells_path(party))["cells"]).to contain_exactly([ 1, 1 ], [ 4, 1 ], [ 5, 1 ])
    end
  end

  describe "round a wall" do
    def beyond_wall(wall_rows)
      rows = Array.new(8) { |y| y < wall_rows ? "...#...." : "........" }
      rows[0] = "..A#...."
      rows[1] = "...#.B.."
      draw_scene(scene, *rows)
      [ scene[:alia], scene[:brom] ].each { |character| far_sighted(character) }
      alia_turn(online: %i[alia_user brom_user])
    end

    it "counts the path walked, not the straight distance" do
      beyond_wall(3)

      expect(read_json(reachable_cells_path(party))["cells"]).to include([ 4, 1 ])
      move_pawn(party, alia_pawn, [ 4, 1 ])
      expect(response).to have_http_status(:success)
      expect(response.parsed_body["movement"]).to eq("used" => 5, "max" => 6, "remaining" => 1)
    end

    it "refuses a visible cell two cells away when the way round is too long" do
      beyond_wall(6)

      expect(read_json(reachable_cells_path(party))["cells"]).not_to include([ 4, 1 ])
      move_pawn(party, alia_pawn, [ 4, 1 ])
      expect([ response.status, response.parsed_body ]).to eq([ 422, impossible_move ])
      expect(cell_of(alia_pawn)).to eq([ 2, 0 ])
    end
  end

  describe "who may ask" do
    it "gives them to the game master for the current participant, a creature included" do
      sign_in_through_form(scene[:gm])
      start_combat(party, characters: [ scene[:alia], scene[:brom] ], creature_tokens: [ scene[:wolf_token] ])

      expect(cells_of(scene[:gm])).to match_array(rectangle(0..5, 0..7) - [ [ 1, 1 ], [ 2, 2 ], [ 3, 1 ] ])
    end

    it "answers 404 to a player out of his turn, without combat, and tells nothing of whose turn it is" do
      sign_in_through_form(scene[:alia_user])
      send_json(:get, reachable_cells_path(party))
      expect(response).to have_http_status(:not_found)

      alia_turn
      participant_id = participant_of(party, scene[:alia]).id
      sign_in_through_form(scene[:brom_user])
      send_json(:get, "#{reachable_cells_path(party)}?participant_id=#{participant_id}")
      expect(response).to have_http_status(:not_found)
    end
  end

  # Alia fights without the party page open: her own pawn sees far, but the
  # table (Brom alone, short-sighted) does not show the wolf.
  describe "a hidden creature on a cell that looks free" do
    before do
      draw_scene(scene, "......", ".A....", "..B...", "......", "......", "....W.", "......", "......")
      far_sighted(scene[:alia])
      short_sighted(scene[:brom])
      alia_turn(online: %i[brom_user])
    end

    it "is announced as an empty cell to the player, as an occupied one to the game master" do
      expect(read_json(reachable_cells_path(party))["cells"]).to include([ 4, 5 ])
      expect(cells_of(scene[:gm])).not_to include([ 4, 5 ])
    end

    it "changes nothing to the answer" do
      before = read_json(reachable_cells_path(party))
      scene[:wolf_token].destroy!

      expect(read_json(reachable_cells_path(party))["cells"]).to match_array(before["cells"])
    end

    it "makes the move fail with the message of any impossible move, no cell counted, nothing broadcast" do
      clear_broadcasts
      move_pawn(party, alia_pawn, [ 4, 5 ])

      expect([ response.status, response.parsed_body ]).to eq([ 422, impossible_move ])
      expect([ cell_of(alia_pawn), movement_used ]).to eq([ [ 1, 1 ], 0 ])
      expect(all_messages(scene)).to be_empty
    end
  end

  # Alia sees [0..2], Brom [5..7]; nobody ever saw [3, 1] nor [4, 1].
  describe "an unseen wall between two visible places" do
    before do
      draw_scene(scene, "##########", "#A....B..#", "##########")
      [ scene[:alia], scene[:brom] ].each { |character| short_sighted(character) }
      alia_turn(online: %i[alia_user brom_user])
    end

    it "is never deduced from the cells given: an unknown cell is not crossed, whatever it holds" do
      open_way = read_json(reachable_cells_path(party))["cells"]
      rewrite_cell(scene[:map], [ 3, 1 ], "wall")

      expect(open_way).to eq([ [ 2, 1 ] ])
      expect(read_json(reachable_cells_path(party))["cells"]).to eq(open_way)
    end

    it "is never deduced from a refusal" do
      answers = %w[empty wall].map do |kind|
        rewrite_cell(scene[:map], [ 3, 1 ], kind)
        move_pawn(party, alia_pawn, [ 5, 1 ])
        [ response.status, response.parsed_body ]
      end

      expect(answers).to all(eq([ 422, impossible_move ]))
    end
  end

  describe "GET /parties/:party_id/combat/reachable_cells, isolation" do
    it_behaves_like "une ressource cloisonnée à la partie" do
      let(:request_format) { :json }
      let(:request_verb) { :get }
      let(:path_for_party) do
        lambda do |target|
          own = target == party
          solo_combat(target, own ? player : other_table_player, own ? game_master : other_table_game_master)
          reachable_cells_path(target)
        end
      end
    end
  end
end

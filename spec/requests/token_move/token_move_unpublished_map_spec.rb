require "rails_helper"
require "json"

# Acceptance (Trello rTjAPG5k "Déplacer un pion"), criteria 6 and 7: client
# decision of 21/11/2026 on an unpublished map. Contract at the top of
# spec/support/token_move_helpers.rb. These examples need the column
# map_states.published_at (Trello ULioS5NQ, PR #129): they are skipped until
# it is merged into main, then run as plain examples.
RSpec.describe "Moving a pawn on an unpublished map", :token_move, type: :request do
  include AccountsHelpers

  # Declared before the let! below so that no map is built without the column.
  before do
    unless map_publication_available?
      skip "needs map_states.published_at from PR #129 (Trello ULioS5NQ), not merged into main yet"
    end
  end

  let(:party) { create(:party, :ready, name: "Table A") }
  let(:other_party) { create(:party, :ready, name: "Table B") }
  let!(:game_master) { gm_of_party(party) }
  let!(:player_a) { player_of_party(party) }
  let!(:player_b) { player_of_party(party) }
  let!(:other_table_gm) { gm_of_party(other_party) }
  let!(:map) { unpublished_move_map_for(party) }
  let!(:pawn_a) { pawn_of(player_a, map, x: 0, y: 0) }
  let!(:pawn_b) { pawn_of(player_b, map, x: 2, y: 0) }

  # A free, walkable cell of the map; [1, 0] is a wall.
  let(:free_cell) { [ 0, 2 ] }
  let(:wall_cell) { [ 1, 0 ] }

  around { |example| with_forgery_protection { example.run } }

  def expect_unchanged(pawn, cell) = expect(cell_of(pawn)).to eq(cell)

  def expect_nothing_broadcast = expect(all_broadcasts).to be_empty

  # No map data and no cell reason (which would reveal a wall or a pawn). The
  # raw body is not scanned for "x" or "y": the test error page echoes the
  # request parameters.
  def expect_no_map_data_in_body
    expect(response.body).not_to include("\"cells\"", "&quot;cells&quot;")
    %w[on_wall occupied outside_grid].each do |reason|
      message = reason_message(reason)
      expect(response.body).not_to include(message) if message
    end
  end

  describe "criterion 6 (client decision 21/11/2026): given an unpublished map and a player of the " \
           "table owning a pawn, when he asks to move his pawn (forged request included, to a free " \
           "cell as to a wall), the request is refused with 404, the position does not change, the " \
           "answer holds no map data and nothing is broadcast" do
    before { sign_in_through_form(player_a) }

    it "refuses the owner moving his pawn to a free cell with 404" do
      patch_move(party, pawn_a.id, x: free_cell[0], y: free_cell[1])

      expect(response).to have_http_status(:not_found)
    end

    it "keeps the pawn on its cell and the map unpublished" do
      patch_move(party, pawn_a.id, x: free_cell[0], y: free_cell[1])

      expect_unchanged(pawn_a, [ 0, 0 ])
      expect(MapState.find(map.id).published_at).to be_nil
    end

    it "broadcasts nothing" do
      patch_move(party, pawn_a.id, x: free_cell[0], y: free_cell[1])

      expect_nothing_broadcast
    end

    it "answers 404 without reason towards a wall: the refusal never reveals the hidden terrain" do
      patch_move(party, pawn_a.id, x: wall_cell[0], y: wall_cell[1])

      expect(response).to have_http_status(:not_found)
      expect_no_map_data_in_body
      expect_unchanged(pawn_a, [ 0, 0 ])
    end

    it "answers the same 404 towards a free cell and towards a pawn (no difference to probe the map)" do
      patch_move(party, pawn_a.id, x: free_cell[0], y: free_cell[1])
      free_answer = [ response.status, response.media_type ]
      patch_move(party, pawn_a.id, x: 2, y: 0)

      expect([ response.status, response.media_type ]).to eq(free_answer)
      expect(response).to have_http_status(:not_found)
      expect_no_map_data_in_body
    end

    it "refuses a forged request claiming the game master role or a published map" do
      token = session_csrf_token
      clear_broadcasts
      patch move_path(party, pawn_a.id),
            params: { x: 0, y: 2, role: "gm", published: true, published_at: "2026-11-01T09:00:00Z" }.to_json,
            headers: { "CONTENT_TYPE" => "application/json", "ACCEPT" => "application/json",
                       "X-CSRF-Token" => token }

      expect(response).to have_http_status(:not_found)
      expect_unchanged(pawn_a, [ 0, 0 ])
      expect(MapState.find(map.id).published_at).to be_nil
      expect_nothing_broadcast
    end

    it "accepts the same move once the game master has published the map (the refusal is due to " \
       "publication only)" do
      map.update_columns(published_at: Time.utc(2026, 11, 1, 9, 0, 0))
      patch_move(party, pawn_a.id, x: free_cell[0], y: free_cell[1])

      expect(response).to have_http_status(:success)
      expect_unchanged(pawn_a, free_cell)
    end
  end

  describe "criterion 7 (client decision 21/11/2026): given an unpublished map and the game master of " \
           "the table, when he moves a pawn to prepare the map, the move is accepted (same cell rules, " \
           "422), stored in the database and broadcast on the game master stream only, never to the table" do
    before { sign_in_through_form(game_master) }

    it "lets the game master move the pawn of a player (2xx) and stores the new cell" do
      patch_move(party, pawn_b.id, x: 3, y: 1)

      expect(response).to have_http_status(:success)
      expect_unchanged(pawn_b, [ 3, 1 ])
    end

    it "keeps the map unpublished after the move" do
      patch_move(party, pawn_b.id, x: 3, y: 1)

      expect(MapState.find(map.id).published_at).to be_nil
    end

    it "broadcasts one token_moved message on the game master stream" do
      patch_move(party, pawn_b.id, x: 3, y: 1)

      messages = move_messages(gm_stream_of(party))
      expect(messages.size).to eq(1)
      expect(messages.first).to include("token_id" => pawn_b.id, "x" => 3, "y" => 1)
    end

    it "broadcasts nothing on the table stream: the players never learn a position on a hidden map" do
      patch_move(party, pawn_b.id, x: 3, y: 1)

      expect(response).to have_http_status(:success)
      expect(broadcasts(table_stream_of(party))).to be_empty
      expect(all_broadcasts.keys).to all(eq(gm_stream_of(party)))
    end

    it "still refuses a wall with 422, changes nothing and broadcasts nothing" do
      patch_move(party, pawn_b.id, x: wall_cell[0], y: wall_cell[1])

      expect(response).to have_http_status(:unprocessable_content)
      expect_unchanged(pawn_b, [ 2, 0 ])
      expect_nothing_broadcast
    end

    it "still refuses a cell holding another pawn with 422" do
      patch_move(party, pawn_b.id, x: 0, y: 0)

      expect(response).to have_http_status(:unprocessable_content)
      expect_unchanged(pawn_b, [ 2, 0 ])
    end
  end

  describe "criterion 7 (another table): the preparation right belongs to the game master of this table only" do
    it "gives the game master of another party a 404 on this unpublished map" do
      sign_in_through_form(other_table_gm)
      patch_move(party, pawn_b.id, x: 3, y: 1)

      expect(response).to have_http_status(:not_found)
      expect_unchanged(pawn_b, [ 2, 0 ])
      expect_nothing_broadcast
    end
  end
end

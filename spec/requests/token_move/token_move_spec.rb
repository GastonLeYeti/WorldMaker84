require "rails_helper"
require "json"

# Acceptance (Trello rTjAPG5k "Déplacer un pion : validation serveur
# (propriétaire, case libre et praticable) et diffusion à la table"),
# criteria 1 to 5. Contract at the top of spec/support/token_move_helpers.rb.
# Maps and pawns are created by factory, never through another ticket's route.
RSpec.describe "Moving a pawn", :token_move, type: :request do
  include AccountsHelpers

  let(:party) { create(:party, :ready, name: "Table A") }
  let(:other_party) { create(:party, :ready, name: "Table B") }
  let!(:game_master) { gm_of_party(party) }
  let!(:player_a) { player_of_party(party) }
  let!(:player_b) { player_of_party(party) }
  let!(:other_table_gm) { gm_of_party(other_party) }
  let!(:other_table_player) { player_of_party(other_party) }
  let!(:stranger) { create(:user) }
  let!(:map) { move_map_for(party) }
  let!(:pawn_a) { pawn_of(player_a, map, x: 0, y: 0) }
  let!(:pawn_b) { pawn_of(player_b, map, x: 2, y: 0) }

  # A free, walkable cell of the map.
  let(:free_cell) { [ 0, 2 ] }

  around { |example| with_forgery_protection { example.run } }

  # Both players are online, so that their pawns stand in sight of the table
  # through the fog of war (spec/support/fog_of_war_helpers.rb).
  before do
    [ player_a, player_b ].each { |user| PartyPresence.register(party_id: party.id, kind: "party", user_id: user.id) }
  end

  def expect_unchanged(pawn, cell) = expect(cell_of(pawn)).to eq(cell)

  def expect_nothing_broadcast = expect(all_broadcasts).to be_empty

  describe "criterion 1: given a player A and the pawn of his neighbour B, when A asks to move it " \
           "(forged request included), the request is refused, the position does not change and " \
           "nothing is broadcast" do
    before { sign_in_through_form(player_a) }

    it "refuses A moving the pawn of B (403 or 404)" do
      patch_move(party, pawn_b.id, x: free_cell[0], y: free_cell[1])

      expect([ 403, 404 ]).to include(response.status)
    end

    it "keeps the pawn of B on its cell" do
      patch_move(party, pawn_b.id, x: free_cell[0], y: free_cell[1])

      expect_unchanged(pawn_b, [ 2, 0 ])
    end

    it "broadcasts nothing when A tries to move the pawn of B" do
      patch_move(party, pawn_b.id, x: free_cell[0], y: free_cell[1])

      expect_nothing_broadcast
    end

    it "refuses a forged request carrying an owner or character parameter (the role is never read " \
       "from the request)" do
      token = session_csrf_token
      clear_broadcasts
      patch move_path(party, pawn_b.id),
            params: { x: 0, y: 2, user_id: player_a.id, character_id: pawn_a.character_id, role: "gm" }.to_json,
            headers: { "CONTENT_TYPE" => "application/json", "ACCEPT" => "application/json",
                       "X-CSRF-Token" => token }

      expect([ 403, 404 ]).to include(response.status)
      expect_unchanged(pawn_b, [ 2, 0 ])
      expect_unchanged(pawn_a, [ 0, 0 ])
      expect_nothing_broadcast
    end

    it "never moves a pawn of another party addressed through the URL of A's party (404)" do
      foreign_map = move_map_for(other_party)
      foreign_pawn = pawn_of(other_table_player, foreign_map, x: 3, y: 1)
      patch_move(party, foreign_pawn.id, x: 0, y: 2)

      expect(response).to have_http_status(:not_found)
      expect_unchanged(foreign_pawn, [ 3, 1 ])
      expect_nothing_broadcast
    end
  end

  describe "criterion 2: given an account foreign to the party or a visitor, when it asks for a move, " \
           "the answer is a 404 (visitor: sign-in) and no position is changed" do
    it "redirects a visitor to the sign-in page and keeps the pawn on its cell" do
      patch_move(party, pawn_a.id, x: 0, y: 2, json: false, signed_in: false)

      expect(response).to redirect_to("/users/sign_in")
      expect_unchanged(pawn_a, [ 0, 0 ])
      expect_nothing_broadcast
    end

    it "gives a stranger a 404 and keeps the pawn on its cell" do
      sign_in_through_form(stranger)
      patch_move(party, pawn_a.id, x: 0, y: 2)

      expect(response).to have_http_status(:not_found)
      expect_unchanged(pawn_a, [ 0, 0 ])
      expect_nothing_broadcast
    end

    it "gives a player of another party a 404 and keeps the pawn on its cell" do
      sign_in_through_form(other_table_player)
      patch_move(party, pawn_a.id, x: 0, y: 2)

      expect(response).to have_http_status(:not_found)
      expect_unchanged(pawn_a, [ 0, 0 ])
      expect_nothing_broadcast
    end

    it "gives the game master of another party a 404 and keeps the pawn on its cell" do
      sign_in_through_form(other_table_gm)
      patch_move(party, pawn_a.id, x: 0, y: 2)

      expect(response).to have_http_status(:not_found)
      expect_unchanged(pawn_a, [ 0, 0 ])
      expect_nothing_broadcast
    end

    it "gives the game master of another party a 404 when he forges the URL of his own party" do
      sign_in_through_form(other_table_gm)
      patch_move(other_party, pawn_a.id, x: 0, y: 2)

      expect(response).to have_http_status(:not_found)
      expect_unchanged(pawn_a, [ 0, 0 ])
      expect_nothing_broadcast
    end

    it "answers an unknown pawn like a foreign one (404)" do
      sign_in_through_form(game_master)
      patch_move(party, TokenPosition.maximum(:id).to_i + 1_000_000, x: 0, y: 2)

      expect(response).to have_http_status(:not_found)
    end

    it "answers an unknown party like a foreign one (404)" do
      sign_in_through_form(stranger)
      patch_move(Party.new(id: Party.maximum(:id).to_i + 1_000_000), pawn_a.id, x: 0, y: 2)

      expect(response).to have_http_status(:not_found)
      expect_unchanged(pawn_a, [ 0, 0 ])
    end

    it "never exposes an e-mail address in a refusal" do
      sign_in_through_form(stranger)
      patch_move(party, pawn_a.id, x: 0, y: 2)

      [ game_master, player_a, player_b ].each { |user| expect(response.body).not_to include(user.email) }
    end
  end

  describe "criterion 3: given a target cell holding a wall, holding another pawn, or outside the grid, " \
           "when the owner asks for the move, it is refused with a reason, the shared position is " \
           "unchanged and nothing is broadcast" do
    before { sign_in_through_form(player_a) }

    def errors_of_response = JSON.parse(response.body).fetch("errors")

    it "refuses a wall cell with a 422 and the French wall message" do
      patch_move(party, pawn_a.id, x: 1, y: 0)

      expect(response).to have_http_status(:unprocessable_content)
      expect(errors_of_response).to include(reason_message("on_wall"))
      expect_unchanged(pawn_a, [ 0, 0 ])
      expect_nothing_broadcast
    end

    it "refuses a cell holding another pawn with a 422 and a French occupied message" do
      message = reason_message("occupied")
      expect(message).to be_a(String), "missing activerecord.errors.models.token_position.attributes.base.occupied"

      patch_move(party, pawn_a.id, x: 2, y: 0)

      expect(response).to have_http_status(:unprocessable_content)
      expect(errors_of_response).to include(message)
      expect_unchanged(pawn_a, [ 0, 0 ])
      expect_unchanged(pawn_b, [ 2, 0 ])
      expect_nothing_broadcast
    end

    [ [ 5, 0 ], [ 0, 3 ], [ -1, 0 ], [ 0, -1 ], [ 99, 99 ] ].each do |x, y|
      it "refuses the cell [#{x}, #{y}] outside the 5 x 3 grid with a 422 and the French outside message" do
        patch_move(party, pawn_a.id, x: x, y: y)

        expect(response).to have_http_status(:unprocessable_content)
        expect(errors_of_response).to include(reason_message("outside_grid"))
        expect_unchanged(pawn_a, [ 0, 0 ])
        expect_nothing_broadcast
      end
    end

    it "refuses a non-integer coordinate (400 or 422) without moving nor broadcasting" do
      patch_move(party, pawn_a.id, x: "abc", y: 1)

      expect([ 400, 422 ]).to include(response.status)
      expect_unchanged(pawn_a, [ 0, 0 ])
      expect_nothing_broadcast
    end
  end

  describe "criterion 3 (game master): the cell rules also bind the game master" do
    before { sign_in_through_form(game_master) }

    it "refuses the game master too when the cell holds another pawn" do
      patch_move(party, pawn_a.id, x: 2, y: 0)

      expect(response).to have_http_status(:unprocessable_content)
      expect_unchanged(pawn_a, [ 0, 0 ])
      expect_nothing_broadcast
    end

    it "refuses the game master too when the cell is a wall" do
      patch_move(party, pawn_a.id, x: 1, y: 0)

      expect(response).to have_http_status(:unprocessable_content)
      expect_unchanged(pawn_a, [ 0, 0 ])
      expect_nothing_broadcast
    end
  end

  describe "criterion 4: given the owner of a pawn and a free walkable cell, when he asks for the move, " \
           "the position is updated in the database and the event is received by the subscribed " \
           "members of this party only" do
    before { sign_in_through_form(player_a) }

    it "accepts the move (2xx) and stores the new cell" do
      patch_move(party, pawn_a.id, x: free_cell[0], y: free_cell[1])

      expect(response).to have_http_status(:success)
      expect_unchanged(pawn_a, free_cell)
    end

    it "accepts a far cell: no distance limit in this ticket" do
      patch_move(party, pawn_a.id, x: 4, y: 2)

      expect(response).to have_http_status(:success)
      expect_unchanged(pawn_a, [ 4, 2 ])
    end

    it "broadcasts one token_moved message with the raw position on the game master stream" do
      patch_move(party, pawn_a.id, x: free_cell[0], y: free_cell[1])

      messages = move_messages(gm_stream_of(party))
      expect(messages.size).to eq(1)
      expect(messages.first).to include("token_id" => pawn_a.id, "x" => free_cell[0], "y" => free_cell[1])
    end

    it "broadcasts one token_moved message on the table stream of the players" do
      patch_move(party, pawn_a.id, x: free_cell[0], y: free_cell[1])

      messages = move_messages(table_stream_of(party))
      expect(messages.size).to eq(1)
      expect(messages.first).to include("token_id" => pawn_a.id, "x" => free_cell[0], "y" => free_cell[1])
    end

    it "only carries allow-listed keys and never an e-mail in the move message" do
      patch_move(party, pawn_a.id, x: free_cell[0], y: free_cell[1])

      [ gm_stream_of(party), table_stream_of(party) ].each do |stream|
        message = move_messages(stream).first
        expect(message).not_to be_nil
        expect(message.keys - TokenMoveHelpers::MOVE_MESSAGE_KEYS).to be_empty
        expect(TokenMoveHelpers::REQUIRED_MOVE_MESSAGE_KEYS - message.keys).to be_empty
      end
      payload = all_broadcasts.values.flatten.join
      [ game_master, player_a, player_b ].each { |user| expect(payload).not_to include(user.email) }
    end

    it "broadcasts on the streams of this party only, nothing on another party nor any other stream" do
      patch_move(party, pawn_a.id, x: free_cell[0], y: free_cell[1])

      expect(all_broadcasts.keys).not_to be_empty
      expect(all_broadcasts.keys).to all(start_with("party:#{party.id}:"))
      expect(broadcasts(gm_stream_of(other_party))).to be_empty
      expect(broadcasts(table_stream_of(other_party))).to be_empty
    end

    it "only moves the requested pawn" do
      patch_move(party, pawn_a.id, x: free_cell[0], y: free_cell[1])

      expect_unchanged(pawn_b, [ 2, 0 ])
    end
  end

  describe "criterion 5: given the game master of the table, when he moves the pawn of a player, the " \
           "move is accepted; a request without a valid CSRF token is rejected without changing anything" do
    before { sign_in_through_form(game_master) }

    it "lets the game master move the pawn of a player (2xx) and stores the new cell" do
      patch_move(party, pawn_b.id, x: 3, y: 1)

      expect(response).to have_http_status(:success)
      expect_unchanged(pawn_b, [ 3, 1 ])
    end

    it "broadcasts the move of the game master on the party streams" do
      patch_move(party, pawn_b.id, x: 3, y: 1)

      expect(move_messages(gm_stream_of(party)).size).to eq(1)
      expect(move_messages(table_stream_of(party)).size).to eq(1)
    end

    it "rejects the game master's move without a CSRF token, changes nothing and broadcasts nothing" do
      patch_move(party, pawn_b.id, x: 3, y: 1, token: :none)

      expect(response).not_to have_http_status(:success)
      expect_unchanged(pawn_b, [ 2, 0 ])
      expect_nothing_broadcast
    end

    it "rejects the game master's move with a forged CSRF token, changes nothing and broadcasts nothing" do
      patch_move(party, pawn_b.id, x: 3, y: 1, token: "forged-token")

      expect(response).not_to have_http_status(:success)
      expect_unchanged(pawn_b, [ 2, 0 ])
      expect_nothing_broadcast
    end
  end

  describe "criterion 5 (owner): the CSRF token is required from a player too" do
    it "rejects the owner's move without a CSRF token, changes nothing and broadcasts nothing" do
      sign_in_through_form(player_a)
      patch_move(party, pawn_a.id, x: 0, y: 2, token: :none)

      expect(response).not_to have_http_status(:success)
      expect_unchanged(pawn_a, [ 0, 0 ])
      expect_nothing_broadcast
    end
  end
end

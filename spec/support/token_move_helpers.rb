# Helpers for the acceptance specs of the move of a pawn (Trello rTjAPG5k
# "Déplacer un pion : validation serveur (propriétaire, case libre et
# praticable) et diffusion à la table").
#
# Contract asked of the developer (the ticket leaves the names free, the specs
# need fixed ones, following docs/flux-temps-reel.md flux 2):
# - route `PATCH /parties/:party_id/token_positions/:id`, JSON body
#   `{ "x": <column>, "y": <row> }` (x = column, y = row, row 0 on top, as
#   MapState#cells[y][x]); a mutation (CSRF, Pundit), the role read from
#   PartyMembership only;
# - the pawn is loaded through the policy scope AND must belong to the map of
#   the party of the URL: a pawn of another party is 404, even for a member of
#   both parties;
# - allowed: the game master of the party for any pawn of its map, a player of
#   the party for the pawn of his own character only. Refused (403 or 404,
#   the application answers 404 for a denied record) for a player moving
#   another player's pawn. 404 for a stranger, a player or the game master of
#   another party, an unknown pawn; a visitor is redirected to the sign-in
#   page; a request without a valid CSRF token is refused;
# - the target cell must lie inside the grid, not be a wall and not hold
#   another pawn of the same map; otherwise 422 JSON `{ "errors" => [String,
#   ...] }` in French: the existing messages
#   `activerecord.errors.models.token_position.attributes.base.outside_grid`
#   and `.on_wall`, and a new one `...base.occupied` for a cell taken by
#   another pawn. A non-integer coordinate is refused (400 or 422);
# - no distance limit (outside the ticket);
# - a refused move changes nothing in the database and broadcasts nothing;
# - an accepted move answers 2xx, updates x and y in the database, then
#   broadcasts `{ "event" => "token_moved", "token_id" => <pawn id>, "x" => x,
#   "y" => y }` on "party:<id>:gm" AND, when the pawn stands in sight after
#   the move, on "party:<id>:table" (fog of war:
#   spec/support/fog_of_war_helpers.rb). The message only holds keys from
#   MOVE_MESSAGE_KEYS (allow-list), never an e-mail; nothing is broadcast on
#   a stream of another party.
#
# The map is published when the column `map_states.published_at` exists
# (Trello ULioS5NQ, PR #129), so that these specs hold before and after it.
#
# Unpublished map (client decision of 21/11/2026, criteria 6 and 7): a player
# moving his own pawn is refused with 404 (the unpublished map is invisible to
# the players, like any record outside his role: no 422 reason that would
# reveal its walls), nothing changes, nothing is broadcast. The game master
# may move any pawn to prepare the map (same cell rules, 422); the move is
# broadcast on "party:<id>:gm" only, never on "party:<id>:table".
module TokenMoveHelpers
  include ActionCable::TestHelper

  MOVE_MESSAGE_KEYS = %w[event token_id character_id x y].freeze
  REQUIRED_MOVE_MESSAGE_KEYS = %w[event token_id x y].freeze
  REASON_KEY = "activerecord.errors.models.token_position.attributes.base.%s".freeze

  def move_path(party, token_id) = "/parties/#{party.id}/token_positions/#{token_id}"
  def gm_stream_of(party) = "party:#{party.id}:gm"
  def table_stream_of(party) = "party:#{party.id}:table"

  def gm_of_party(party) = create(:user).tap { |user| create(:party_membership, :game_master, party: party, user: user) }
  def player_of_party(party) = create(:user).tap { |user| create(:party_membership, :player, party: party, user: user) }

  def sign_in_through_form(account)
    token = csrf_token_from("/users/sign_in")
    post "/users/sign_in", params: { authenticity_token: token,
                                     user: { email: account.email, password: valid_password } }
  end

  # A valid CSRF token of the current session.
  def session_csrf_token(signed_in: true)
    get(signed_in ? "/users/edit" : "/users/sign_in")
    response.body[/name="csrf-token" content="([^"]+)"/, 1]
  end

  # Sends a move as the current session. +token+ nil: a fresh valid token;
  # :none: no token header. +json+ false: no JSON Accept (navigational visitor).
  def patch_move(party, token_id, x:, y:, token: nil, json: true, signed_in: true)
    token = session_csrf_token(signed_in: signed_in) if token.nil?
    headers = { "CONTENT_TYPE" => "application/json" }
    headers["ACCEPT"] = "application/json" if json
    headers["X-CSRF-Token"] = token unless token == :none
    clear_broadcasts
    patch move_path(party, token_id), params: { x: x, y: y }.to_json, headers: headers
  end

  # A 5 x 3 map, a wall on [1, 0], everything else empty, published when the
  # publication column exists.
  def move_map_for(party)
    cells = Array.new(3) { Array.new(5) { "empty" } }
    cells[0][1] = "wall"
    create(:map_state, party: party, width: 5, height: 3, cells: cells, start_points: []).tap do |map|
      map.update_columns(published_at: Time.utc(2026, 11, 1, 9, 0, 0)) if MapState.column_names.include?("published_at")
    end
  end

  # Whether the publication column of PR #129 exists in the schema.
  def map_publication_available? = MapState.column_names.include?("published_at")

  # The same 5 x 3 map as move_map_for, left unpublished.
  def unpublished_move_map_for(party)
    move_map_for(party).tap { |map| map.update_columns(published_at: nil) }
  end

  # The pawn of the sheet of +user+ in the party of +map+, on [x, y].
  def pawn_of(user, map, x:, y:)
    character = create(:character, party: map.party, user: user)
    create(:token_position, map_state: map, character: character, x: x, y: y)
  end

  def cell_of(pawn) = TokenPosition.find(pawn.id).then { |fresh| [ fresh.x, fresh.y ] }

  # Forgets what the setup broadcast, so that only the move is observed.
  def clear_broadcasts = ActionCable.server.pubsub.clear

  # Every message broadcast so far, by stream (test cable adapter).
  def all_broadcasts = (ActionCable.server.pubsub.instance_variable_get(:@channels_data) || {}).select { |_, v| v.any? }

  def move_messages(stream)
    broadcasts(stream).map { |raw| JSON.parse(raw) }.select { |message| message["event"] == "token_moved" }
  end

  def reason_message(reason) = I18n.t(format(REASON_KEY, reason), default: nil)
end

RSpec.configure { |config| config.include TokenMoveHelpers, token_move: true }

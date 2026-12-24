# Helpers for the acceptance specs of the tactical combat: reachable cells,
# range and targets of a weapon, placement phase, shapes of the area weapons
# (docs/combat.md, docs/armes-et-inventaire.md). It completes the contract of
# spec/support/combat_helpers.rb.
#
# Contract asked of the developer. A cell is [x, y] on the wire.
#
# Domain (pure Ruby, app/domain/rules). `grid` is the port of
# Fog::SymmetricShadowcasting (width, height, opaque?(x, y)).
# - `Rules::Movement.reachable(grid:, from:, steps:, blocked: [], occupied: [])`
#   -> Hash { [x, y] => cost }: a step goes to one of the 8 neighbours and costs
#   1, a diagonal step included, whatever the cells beside it. `blocked` cells
#   and walls are never crossed; `occupied` cells are crossed but are never a
#   destination; `from` is not in the result.
# - `Rules::AreaShapes::SIZES` = { "cell" => [0], "cross" => [1, 2, 3],
#   "circle" => [1, 2, 3], "line" => [3, 5, 7], "cone" => [2, 3, 4] };
#   `Rules::AreaShapes.cells(shape:, size:, grid:, origin:, aim: nil,
#   direction: nil)` -> the touched cells, inside the grid, walls excluded.
#   cell, cross and circle are laid on `aim` (their origin of effect); line and
#   cone start from `origin`, the attacker, who is spared, towards `direction`
#   (n ne e se s sw w nw, y grows downwards). A cell is touched only when no
#   wall separates it from the origin of effect (same sight as the fog; mind
#   that the reach of the fog is Euclidean, not the one of a shape).
#
# What the server works on
# - Game master: the real map.
# - Player: what he knows. Known cells = cells visible to the table
#   (PartyVision.visible_cells), view of his own pawn (PartyVision.pawn_view)
#   and, while the fog memory is on, cells already seen. A creature or a pawn
#   exists for him only on a cell visible to the table (what
#   TableProjection.creature_tokens shows). Consequences:
#   - path: only known cells are crossed, so the answer is the same whatever an
#     unknown cell holds; a destination must be visible to the table or to his
#     own pawn;
#   - a hidden creature is ignored: its cell is announced as if it were empty;
#   - range and area: an unknown cell counts as empty, never as a wall.
# - Pawns of the other camp (character against creature) block the way, those
#   of the same camp are crossed; nobody stops on an occupied cell.
#
# Reads (JSON, change and broadcast nothing), for the CURRENT participant: the
# game master for any, a player for his own character only. 404 for anybody
# else, during the placement phase (targeting, area) and without active combat.
# Shape, size and range are read from the weapon, never from the request. The
# weapon belongs to the universe of the party (404 otherwise).
# - `GET /parties/:party_id/combat/reachable_cells` -> { "cells" => [cell] },
#   with the cells left; during the placement phase, a player gets the cells
#   where he may place his own pawn (his start cell included once he left it).
# - `GET /parties/:party_id/combat/targeting?armory_id=` ->
#   { "range", "cells", "targets" }: range = that of the weapon (1 when it has
#   none), for a line or a cone its size; cells = those within range (diagonal
#   = 1), the cell of the attacker included, walls (known ones) excluded;
#   targets = ids of the other participants within range, in the field of view
#   of the attacker (PartyVision.pawn_view for a character, no radius for a
#   creature) for a targeted or melee weapon, without any sight condition
#   for an area weapon.
# - `GET /parties/:party_id/combat/area?armory_id=&x=&y=` (cell, cross, circle)
#   or `&direction=` (line, cone) -> { "cells", "touched" }: touched = ids of
#   the participants standing on these cells, attacker and allies included, for
#   a player only those he sees. 422 when the aim is missing, off the grid, out
#   of range or a (known) wall, when the direction is unknown, and for a weapon
#   without area.
#
# Moves (existing PATCH /parties/:party_id/token_positions/:id)
# - during the turn of his character a player moves to a reachable cell only and
#   the cost of the path is counted (not the straight distance). Every
#   impossible cell of the grid (wall, occupied, hidden creature, unseen, too
#   far) gets one and the same 422:
#   `token_positions.errors.cell_not_visible` (« Ce déplacement n'est pas
#   possible. »). The refusal out of turn is unchanged.
#
# Placement phase
# - `POST /parties/:party_id/combat` takes `placement` (true / false, strictly
#   read, false by default, 422 otherwise);
# - `phase` in GmProjection.combat and TableProjection.combat: "placement" or
#   "turns" (allowed in TvProjection.initiative too). During the placement no
#   participant is current; next turn and action economy are refused (4xx);
# - a player fighting moves his pawn at most 6 cells (path) away from his start
#   cell, not from the last one; no movement is counted. The start cell is the
#   one at launch, or the last one chosen by the game master for him. The game
#   master places pawns and creatures freely with the existing routes;
# - `DELETE /parties/:party_id/combat/placement` (game master only) closes it:
#   round 1, first participant current, usual answer and broadcasts of a combat
#   mutation; 4xx when the phase is already closed.
#
# Arsenal
# - `armories.area_shape` (string) and `armories.area_size` (integer): required
#   and consistent with SIZES for an area weapon, both NULL otherwise; errors on
#   `:area_shape` / `:area_size`, same rule as a CHECK constraint;
# - migration: existing area weapons become circles of radius 1 (reversible);
# - UniverseSeedLoader reads the optional keys `area_shape` and `area_size` of
#   weapons.json, an area weapon without them being a circle of radius 1;
# - OfficialUniverseCopier copies both.
module TacticalCombatHelpers
  LETTERS = { "A" => :alia, "B" => :brom, "W" => :wolf_token, "G" => :ghoul_token }.freeze

  # The scene of CombatHelpers laid out as drawn by +rows+: "#" a wall, any
  # other character an empty cell, A Alia, B Brom, W the wolf, G the ghoul. A
  # fighter missing from the drawing leaves the map.
  def draw_scene(scene, *rows)
    cells = rows.map { |row| row.chars.map { |char| char == "#" ? "wall" : "empty" } }
    scene[:map].update_columns(width: cells.first.size, height: cells.size, cells: cells, seen_cells: "")
    tokens = LETTERS.transform_values { |key| scene[key].is_a?(Character) ? scene[key].token_position : scene[key] }
    tokens.each_value.with_index { |token, index| token.update_columns(x: 100 + index, y: 100) }
    tokens.each { |letter, token| draw_token(rows, letter, token) }
    scene
  end

  def draw_token(rows, letter, token)
    y = rows.index { |row| row.include?(letter) }
    y ? token.update_columns(x: rows[y].index(letter), y: y) : token.destroy!
  end

  # Turns one cell of the map into +kind+, behind the back of everybody.
  def rewrite_cell(map, cell, kind)
    cells = map.reload.cells.map(&:dup)
    cells[cell[1]][cell[0]] = kind
    map.update_columns(cells: cells)
  end

  # Vision large enough to see every cell no wall hides, or one cell only.
  def far_sighted(character) = character.update!(vision_adjustment: 10)
  def short_sighted(character) = character.update!(vision_adjustment: -10)

  # Starts the combat as the game master, passes the turns up to Alia's.
  def start_until_alia(scene, characters: [ scene[:alia], scene[:brom] ], creature_tokens: [])
    sign_in_through_form(scene[:gm])
    combat = start_combat(scene[:party], characters: characters, creature_tokens: creature_tokens)
    until current_name(combat) == "Alia"
      send_json(:post, combat_path(scene[:party], "/next_turn"))
      combat = response.parsed_body["combat"]
    end
    combat
  end

  def participant_of(party, fighter)
    column = fighter.is_a?(Character) ? :character_id : :creature_token_id
    Combat.active_for(party).participants.find_by!(column => fighter.id)
  end

  def reachable_cells_path(party) = combat_path(party, "/reachable_cells")
  def targeting_path(party, weapon, **extra) = combat_path(party, "/targeting?#{{ armory_id: weapon.id, **extra }.to_query}")
  def area_path(party, weapon, **aim) = combat_path(party, "/area?#{{ armory_id: weapon.id, **aim }.to_query}")
  def placement_path(party) = combat_path(party, "/placement")

  # Successful JSON read as the signed-in account.
  def read_json(path)
    send_json(:get, path)
    expect(response).to have_http_status(:ok)
    response.parsed_body
  end

  def move_pawn(party, pawn, cell)
    send_json(:patch, "/parties/#{party.id}/token_positions/#{pawn.id}", { x: cell[0], y: cell[1] })
  end

  def cell_of(token) = token.class.find(token.id).then { |fresh| [ fresh.x, fresh.y ] }

  # Cells of the rectangle +columns+ x +rows+.
  def rectangle(columns, rows) = columns.to_a.product(rows.to_a)

  def impossible_move = { "errors" => [ I18n.t("token_positions.errors.cell_not_visible") ] }

  # Everything broadcast to the party since the last clear_broadcasts.
  def all_messages(scene)
    party = scene[:party]
    personal = %i[alia_user brom_user].map { |key| PlayerCombatChannel.stream_name(party.id, scene[key].id) }
    [ gm_stream_of(party), table_stream_of(party), screen_stream_of(party), *personal ].flat_map { |name| stream_messages(name) }
  end

  # A combat of +target_party+ whose only, hence current, participant is the
  # character of +account+ (isolation matrix).
  def solo_combat(target_party, account, game_master, placement: false)
    character = character_on_map(target_party, account, name: "Solo", cell: [ 1, 1 ], points: CombatHelpers::ALIA_POINTS)
    start_combat_aside(target_party, game_master, characters: [ character ], placement: placement)
  end
end

RSpec.configure { |config| config.include TacticalCombatHelpers, combat: true }

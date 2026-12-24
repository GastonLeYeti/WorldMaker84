# Helpers for the acceptance specs of the weapons offered during a combat and
# of the aim a player shows to his game master (docs/combat.md). It completes
# the contract of spec/support/tactical_combat_helpers.rb.
#
# Contract asked of the developer
#
# Weapons of a player
# - A player uses only the weapons his race and his job may equip
#   (`Armory#equippable_by?`). Any other one is a 404 for him on `targeting`,
#   `area` and `aim`, exactly like a weapon of another universe. The game master
#   may use every weapon of the universe of the party.
# - `GET /parties/:party_id/combat/weapons` -> { "weapons" => [WEAPON_KEYS] },
#   sorted by name, armors excluded: the equippable ones for a player who has a
#   sheet, all of them for the game master. Readable by the members of the party
#   while a combat is active, whoever is current, placement phase included; 404
#   otherwise. The unavailable weapons are left out, not flagged.
#
# Aim shown to the game master
# - `POST /parties/:party_id/combat/aim` { armory_id, x, y } or
#   { armory_id, direction }, for the player whose character is the current
#   participant only. 404 for anybody else (the game master included, who
#   already reads `area`), without active combat and during the placement phase.
#   CSRF and Pundit as for every mutation. Nothing is stored: no action, no
#   movement, no fog.
# - The server computes everything from the weapon, the pawn and the map; any
#   other key of the request is ignored.
#   - area weapon: same validation of the aim as `GET .../combat/area` (422);
#   - targeted or melee weapon: takes x and y, touches the aimed cell only; 422
#     when it is off the grid, out of range, a known wall or out of the field of
#     view of the attacker. An empty cell is a valid aim, so that the answer
#     never tells whether somebody stands there.
# - Answer 200 { "cells", "touched" }, worked out on what the player knows (same
#   answer as `area` for an area weapon). It is the same whatever a hidden cell
#   holds, creature or wall.
# - One broadcast, on the game master stream only:
#   { event: "aim_shown", aim: { participant_id, weapon: { id, name, damage },
#   cell: [x, y] or nil, direction: "e" or nil, cells: [[x, y]], touched:
#   [{ name, participant_id, character_id, creature_token_id }] } }, worked out
#   on the real map: `cell` is nil for a line or a cone, `direction` nil
#   otherwise; `touched` holds every pawn standing on the cells, hidden
#   creatures and pawns out of the fight included (participant_id nil for the
#   latter). An aim laid on a wall the player never saw touches nothing.
# - `rate_limit`: 20 aims a minute per account; the next one gets 429
#   { "errors" => [String] } and broadcasts nothing.
module CombatAimHelpers
  WEAPON_KEYS = %w[id name damage range range_type area_shape area_size].freeze
  AIM_LIMIT = 20

  def weapons_path(party) = combat_path(party, "/weapons")
  def aim_path(party) = combat_path(party, "/aim")

  def show_aim(party, weapon, token: nil, **aim)
    send_json(:post, aim_path(party), { armory_id: weapon.id, **aim }, token: token)
  end

  # Shows an accepted aim and returns the answer given to the player.
  def accepted_aim(party, weapon, **aim)
    show_aim(party, weapon, **aim)
    expect(response).to have_http_status(:ok)
    response.parsed_body
  end

  def last_aim(party) = events(gm_stream_of(party), "aim_shown").last&.fetch("aim")

  # Entry of `touched` for +fighter+ in the message to the game master.
  def touched_entry(party, fighter, fighting: true)
    character = fighter.is_a?(Character)
    { "name" => fighter.name, "participant_id" => (participant_of(party, fighter).id if fighting),
      "character_id" => (fighter.id if character), "creature_token_id" => (fighter.id unless character) }
  end
end

RSpec.configure { |config| config.include CombatAimHelpers, combat: true }

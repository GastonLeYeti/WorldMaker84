# Helpers for the acceptance specs of the game master settings of the fog of
# war: memory of the fog switched on or off, manual adjustment of the vision
# radius of a character. The scene is the one of spec/support/fog_of_war_helpers.rb
# (tag the example group with both :fog_of_war and :fog_gm_controls).
#
# Contract asked of the developer (docs/carte-et-brouillard-de-guerre.md leaves
# the names free, the specs need fixed ones):
#
# Storage
# - column `map_states.fog_memory`, boolean, NOT NULL, default true: the memory
#   of the fog of the party (one map per party). A new map has it on.
# - column `characters.vision_adjustment`, integer, NOT NULL, default 0, with a
#   CHECK constraint in the database: between -10 and +10 (both included).
#
# Memory switched off
# - the fog is binary: TableProjection.map_state gives every cell "visible" or
#   "unseen", never "seen"; a cell out of sight has no kind (nil), even when it
#   is in the history. Same for the TV (TvProjection) and every message of the
#   table and TV streams (initial_state, fog_updated, map_updated,
#   map_published), at any depth.
# - `map_states.seen_cells` is kept untouched: neither read nor merged with the
#   cells visible meanwhile. Switching the memory back on shows the history
#   again (only the cells seen while it was on).
#
# Vision radius
# - Rules::VisionRadius.call(character:, item_bonus: 0) reads
#   `character.vision_adjustment` too: its Result gains the member
#   `adjustment`, and radius = max(1, BASE + skill_bonus + item_bonus +
#   adjustment). The adjustment adds to the automatic computation, it never
#   replaces it.
# - GmProjection.vision(party): every character of the party, ordered by id,
#   each exactly { id, name, base, skill, items, adjustment, total }
#   (id = the id of the character, total = the final radius). Never in a
#   projection of the table or the TV.
#
# Routes (HTTP mutations, CSRF, Pundit, game master of the party only; a
# player or a stranger gets 404, a visitor is redirected to the sign-in page)
# - PATCH /parties/:party_id/map/fog_memory, parameter `fog_memory`: true or
#   false (JSON boolean, or the strings "true" / "false"); anything else: 422
#   and nothing changes. 404 when the party has no map. Answers 200
#   { "fog_memory" => <the stored value> }.
# - PATCH /parties/:party_id/characters/:id/vision_adjustment, parameter
#   `vision_adjustment`: an integer from -10 to +10 (JSON integer, or a string
#   of digits with an optional sign); anything else (out of bounds, decimal,
#   text, missing): 422 and nothing changes. The character is looked up among
#   the characters of the party in the URL: a character of another party is a
#   404. Answers 200 { "vision" => <entry of GmProjection.vision> }.
# - both recompute the fog of a published map and broadcast fog_updated on the
#   table stream and the TV screen stream (PartyVision); nothing reaches the
#   table nor the TV when the map is unpublished.
# - the names radius, vision_radius, skill_bonus and item_bonus stay out of
#   every route and controller (spec/domain/rules/vision_radius_spec.rb).
#
# Party channel
# - the initial_state of the game master, when a map is served, also carries
#   `fog_memory` (boolean) and `vision` (GmProjection.vision(party)).
# - nothing of the adjustment reaches a player or the TV: no key `vision`,
#   `adjustment` nor `vision_adjustment` in any message of the table or TV
#   streams, at any depth.
module FogGmControlsHelpers
  VISION_ENTRY_KEYS = %w[id name base skill items adjustment total].freeze
  ADJUSTMENT_KEYS = %w[vision adjustment vision_adjustment].freeze
  MIN_ADJUSTMENT = -10
  MAX_ADJUSTMENT = 10

  def fog_memory_path(party) = "/parties/#{party.id}/map/fog_memory"

  def vision_adjustment_path(party, character_id) = "/parties/#{party.id}/characters/#{character_id}/vision_adjustment"

  # A valid CSRF token of the current session (the account page once signed
  # in, the sign-in page for a visitor).
  def fog_controls_csrf_token(signed_in: true)
    get(signed_in ? "/users/edit" : "/users/sign_in")
    response.body[/name="csrf-token" content="([^"]+)"/, 1]
  end

  # Sends a JSON PATCH with +body+; +token+ :none sends no CSRF token. The
  # broadcasts are cleared first, so that only those of this request remain.
  def fog_controls_patch(path, body, token: nil, signed_in: true)
    token = fog_controls_csrf_token(signed_in: signed_in) if token.nil?
    headers = { "CONTENT_TYPE" => "application/json", "ACCEPT" => "application/json" }
    headers["X-CSRF-Token"] = token unless token == :none
    ActionCable.server.pubsub.clear
    patch path, params: body.to_json, headers: headers
  end

  def patch_fog_memory(party, value, **options) = fog_controls_patch(fog_memory_path(party), { fog_memory: value }, **options)

  def patch_vision_adjustment(party, character_id, value, **options)
    fog_controls_patch(vision_adjustment_path(party, character_id), { vision_adjustment: value }, **options)
  end

  def fog_memory_of(map) = MapState.find(map.id).fog_memory
  def adjustment_of(character_id) = Character.find(character_id).vision_adjustment
  def seen_bits_of(map) = MapState.find(map.id).seen_cells

  # Asserts that no "seen" state appears anywhere in +payload+ (any message,
  # any depth), nor the kinds listed in +hidden_kinds+.
  def expect_binary_fog(payload, hidden_kinds: [])
    json = JSON.generate(payload)
    expect(json).not_to include('"seen"')
    hidden_kinds.each { |kind| expect(json).not_to include(%("#{kind}")) }
  end

  # Every key found at any depth of +value+.
  def deep_key_names(value)
    case value
    when Hash then value.keys.map(&:to_s) + value.values.flat_map { |item| deep_key_names(item) }
    when Array then value.flat_map { |item| deep_key_names(item) }
    else []
    end
  end

  def expect_no_adjustment_key(payload)
    expect(deep_key_names(JSON.parse(JSON.generate(payload))) & ADJUSTMENT_KEYS).to be_empty
  end
end

RSpec.configure { |config| config.include FogGmControlsHelpers, fog_gm_controls: true }

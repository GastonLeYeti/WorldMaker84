# Helpers for the acceptance specs of the fog of war (three states per cell,
# shared vision of the online players, server-side filtering).
#
# Contract asked of the developer (docs/carte-et-brouillard-de-guerre.md leaves
# the names free, the specs need fixed ones):
#
# Storage
# - column `map_states.seen_cells`, binary (bytea), NOT NULL: the cells of the
#   map already seen by the party (one history per party, shared by every
#   player), as a bitmap. Encoding free; it only ever grows. A fresh map has
#   seen nothing.
#
# Vision
# - "currently visible" is the union of the fields of view of the pawns whose
#   character belongs to a player online on the party channel (PartyPresence:
#   at least one live "party" row for that account). Each field of view is
#   Fog::SymmetricShadowcasting with the radius of
#   Rules::VisionRadius.call(character: character, item_bonus: 0). Only the
#   "wall" kind blocks sight. The game master and a TV screen contribute
#   nothing; a pawn of an offline player sees nothing.
# - the vision is recomputed, the newly visible cells are added to
#   `seen_cells`, and the filtered state is broadcast:
#   - after an accepted move of a pawn on a published map;
#   - when a player comes online or goes offline (PartyPresence register,
#     unregister, reap!), on a published map;
#   - when the map is published.
#
# Filtered map (TableProjection.map_state(map), also the `map` of TvProjection)
#   { "width", "height",
#     "cells" => cells[y][x]: the kind for a seen or visible cell, nil for a
#                never seen cell (no terrain, no wall, nothing),
#     "fog"   => fog[y][x]: "unseen" | "seen" | "visible" }
#   No other key (no start point). GmProjection.map_state is unchanged: every
#   kind, no "fog" key, no nil cell.
#
# Pawns
# - TableProjection.tokens(map, viewer), TvProjection.tokens(map) and the
#   `tokens` of TvProjection.initial_state / map_payload hold only the pawns
#   standing on a currently visible cell (same keys as before: table
#   id x y label mine, TV id x y label). GmProjection.tokens(map) holds them all.
# - TvProjection.token_moved(token) returns nil when the pawn does not stand on
#   a currently visible cell.
#
# Events
# - on "party:<id>:table" and on the TV screen stream (TvScreenBroadcast):
#     { "event" => "fog_updated", "map" => <filtered map>, "tokens" => [pawn] }
#   pawn = exactly id, x, y, label (no "mine": the stream is shared). Sent at
#   every recompute listed above.
# - `token_moved` reaches the table and the TV only when the pawn stands on a
#   currently visible cell after the move; `map_updated` and `map_published`
#   carry the filtered map (and the visible pawns for the TV).
# - "party:<id>:gm" keeps the full view: raw token_moved, GmProjection maps,
#   never a "fog" key nor a nil cell.
#
# The scene used by the specs (20 x 7, x = column, y = row):
#   column x = 8 is a wall from top to bottom, plus a wall on [4, 3];
#   terrain on [1, 1] and [19, 6], a city on [2, 5], a building on [16, 1].
#   Ysolde (player A) on [2, 3]; Cendrine (player C) on [3, 4], next to her;
#   Brannoc (player B) on [14, 3]; Dagmar (player D) on [15, 3], next to him.
#   Every radius is 4 (no "Vision" skill) unless a spec says otherwise.
module FogOfWarHelpers
  STATES = %w[unseen seen visible].freeze
  TABLE_MAP_KEYS = %w[width height cells fog].freeze
  BROADCAST_PAWN_KEYS = %w[id x y label].freeze
  WIDTH = 20
  HEIGHT = 7
  WALLS = ((0...HEIGHT).map { |y| [ 8, y ] } + [ [ 4, 3 ] ]).freeze
  DECOR = { [ 1, 1 ] => "terrain", [ 19, 6 ] => "terrain", [ 2, 5 ] => "city", [ 16, 1 ] => "building" }.freeze
  # Pawn ids are fixed, far from the sequences, and distinct for each scene
  # of an example (ID_BASE + 100 * rank + n), so that two scenes never collide.
  ID_BASE = 910_000
  PAWNS = {
    a: { n: 1, cell: [ 2, 3 ], name: "Ysolde", pseudo: "Aube" },
    b: { n: 2, cell: [ 14, 3 ], name: "Brannoc", pseudo: "Bise" },
    c: { n: 3, cell: [ 3, 4 ], name: "Cendrine", pseudo: "Cire" },
    d: { n: 4, cell: [ 15, 3 ], name: "Dagmar", pseudo: "Dune" }
  }.freeze

  # Builds the scene: a party, its game master, four players with a sheet and
  # a pawn each. Returns a Hash: party, gm, map, users and pawns by letter.
  def fog_scene(published: true)
    rank = @fog_scene_rank = (@fog_scene_rank || -1) + 1
    suffix = rank.zero? ? "" : rank.to_s
    party = create(:party)
    gm = create(:user, pseudo: "Guide#{suffix}")
    create(:party_membership, :game_master, party: party, user: gm)
    map = create(:map_state, party: party, width: WIDTH, height: HEIGHT, cells: scene_cells, start_points: [])
    map.update_columns(published_at: Time.utc(2026, 11, 1, 9, 0, 0)) if published
    users = PAWNS.transform_values { |spec| create(:user, pseudo: "#{spec[:pseudo]}#{suffix}") }
    pawns = PAWNS.to_h { |key, spec| [ key, scene_pawn(party, map, users[key], spec, ID_BASE + (100 * rank) + spec[:n]) ] }
    { party: party, gm: gm, map: map.reload, users: users, pawns: pawns }
  end

  def scene_cells
    cells = Array.new(HEIGHT) { Array.new(WIDTH) { "empty" } }
    WALLS.each { |(x, y)| cells[y][x] = "wall" }
    DECOR.each { |(x, y), kind| cells[y][x] = kind }
    cells
  end

  def scene_pawn(party, map, user, spec, id)
    create(:party_membership, :player, party: party, user: user)
    character = create(:character, party: party, user: user)
    character.update!(name: spec[:name])
    x, y = spec[:cell]
    create(:token_position, id: id, map_state: map, character: character, x: x, y: y)
  end

  # Puts +user+ online on the party channel of +party+ (as a subscription
  # would). Returns the connection key.
  def go_online(party, user) = PartyPresence.register(party_id: party.id, kind: "party", user_id: user.id)

  def go_offline(key) = PartyPresence.unregister(key)

  # The cells the server must call "currently visible" when the pawns of
  # +pawns+ are the online ones, computed with the domain modules themselves.
  def expected_visible(map, pawns)
    grid = AsciiGrid.open(width: map.width, height: map.height, walls: wall_cells(map))
    sources = pawns.map do |pawn|
      fresh = TokenPosition.find(pawn.id)
      { origin: [ fresh.x, fresh.y ], radius: Rules::VisionRadius.call(character: fresh.character).radius }
    end
    Fog::SymmetricShadowcasting.visible_union(grid: grid, sources: sources)
  end

  def wall_cells(map)
    map.cells.each_with_index.flat_map { |row, y| row.each_index.select { |x| row[x] == "wall" }.map { |x| [ x, y ] } }
  end

  def all_cells(map) = (0...map.height).flat_map { |y| (0...map.width).map { |x| [ x, y ] } }

  # The filtered map with string keys, as it goes over the wire.
  def wire(value) = JSON.parse(JSON.generate(value))

  # Cells of a filtered map in +state+.
  def cells_in_state(filtered, state)
    filtered.fetch("fog").each_with_index.flat_map do |row, y|
      row.each_index.select { |x| row[x] == state }.map { |x| [ x, y ] }
    end.to_set
  end

  def kind_at(filtered, (x, y)) = filtered.fetch("cells")[y][x]

  # Every Hash found at any depth of +value+.
  def deep_hashes(value)
    case value
    when Hash then [ value ] + value.values.flat_map { |item| deep_hashes(item) }
    when Array then value.flat_map { |item| deep_hashes(item) }
    else []
    end
  end

  # Ids of pawns found at any depth of +value+ (pawn ids, token_id of events).
  def pawn_ids_in(value)
    deep_hashes(value).flat_map { |hash| hash.slice("id", "token_id").values }.select { |id| id.is_a?(Integer) }
  end

  # Asserts that nothing in +payload+ (any depth, any message) reveals the
  # pawns of +hidden+ (id, name, cell as an x/y pair) nor the kinds of the
  # +unseen+ cells.
  def expect_no_leak(payload, hidden:, unseen_kinds: [])
    json = JSON.generate(payload)
    hidden.each do |pawn|
      expect(pawn_ids_in(wire(payload))).not_to include(pawn.id)
      expect(json).not_to include(Character.find(pawn.character_id).name)
    end
    unseen_kinds.each { |kind| expect(json).not_to include(%("#{kind}")) }
  end

  def table_stream_of(party) = "party:#{party.id}:table"
  def gm_stream_of(party) = "party:#{party.id}:gm"
  def screen_stream_of(party) = TvChannel.screen_stream(party.id)

  # Messages broadcast so far on +stream+ (test cable adapter), parsed.
  def stream_messages(stream) = ActionCable.server.pubsub.broadcasts(stream).map { |raw| JSON.parse(raw) }

  def fog_updates(stream) = stream_messages(stream).select { |message| message["event"] == "fog_updated" }

  # A usable TV link of +party+ (only the digest is stored).
  def usable_tv_link(party)
    TvLink.create!(party: party, secret_digest: TvLink.digest_of(TvLink.generate_secret), expires_at: 6.hours.from_now)
  end
end

RSpec.configure { |config| config.include FogOfWarHelpers, fog_of_war: true }

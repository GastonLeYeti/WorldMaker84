# Example data of the "showcase" previews, from which the images of the public
# site are captured: one fictional evening of play (the party « Les Cendres de
# Valmorne », four players) used by every preview of the group. Texts of the
# interface come from config/locales/fr.yml; only names and figures are made up.
module ShowcaseSamples
  PARTY_NAME = "Les Cendres de Valmorne".freeze
  DEFENSE = 14

  module_function

  # The attack roll of a player against the defense of the wolf.
  def attack(who, die_value, modifier: 3)
    ReactIslands::DiceSamples.result([ ReactIslands::DiceSamples.die("d20", die_value) ], modifier: modifier, defense: DEFENSE,
                                     verdict: "hit", who: who, seed: die_value * 7, id: "attack-#{who.downcase}")
  end

  def attack_history
    [ { id: "h-maelle", who: "Maëlle", kind: "virtual", result: attack("Maëlle", 13) },
      { id: "h-oren", who: "Oren", kind: "virtual", result: attack("Oren", 12) } ]
  end

  # Oren rolls his own dice at the table and types the result.
  def physical_roll
    result = ReactIslands::DiceSamples.result([ ReactIslands::DiceSamples.die("d20", 12) ], modifier: 3, who: "Oren", seed: 84, id: "physical-oren")
    [ { id: "h-physical", who: "Oren", kind: "physical", result: result } ]
  end

  # Turn order: +round+ 1 opens the fight, round 2 follows it (the wolf is wounded).
  def initiative(round: 1)
    participants = ReactIslands::CombatSamples
    if round == 1
      [ participants.participant(1, "Maëlle", "player", 17, hp: [ 18, 20 ], current: true),
        participants.participant(2, "Loup des brumes", "hostile", 14, hp: [ 12, 12 ]),
        participants.participant(3, "Oren", "player", 9, hp: [ 24, 24 ]) ]
    else
      [ participants.participant(1, "Maëlle", "player", 17, hp: [ 18, 20 ], current: true),
        participants.participant(2, "Loup des brumes", "hostile", 14, hp: [ 6, 12, "wounded" ]),
        participants.participant(3, "Oren", "player", 9, hp: [ 24, 24 ]),
        participants.participant(4, "Selka", "player", 8, hp: [ 14, 14 ]),
        participants.participant(5, "Brann", "player", 6, hp: [ 16, 16 ]) ]
    end
  end

  # The map of the evening, 16 x 10: the forest to the west, the village in the
  # south, a walled dungeon in the north-east, the start point at the forest edge.
  def map
    cells = Array.new(10) { Array.new(16, "empty") }
    forest = { 1 => 2..6, 2 => 1..7, 3 => 1..7, 4 => 1..7, 5 => 2..7, 6 => 2..6, 7 => 3..5 }
    forest.each { |row, columns| columns.each { |column| cells[row][column] = "terrain" } }
    (10..14).each { |column| [ 1, 4 ].each { |row| cells[row][column] = "wall" } }
    [ 2, 3 ].each { |row| [ 10, 14 ].each { |column| cells[row][column] = "wall" } }
    cells[4][12] = "empty"
    [ [ 9, 7 ], [ 10, 7 ], [ 9, 8 ], [ 10, 8 ] ].each { |x, y| cells[y][x] = "city" }
    [ [ 12, 7 ], [ 12, 8 ] ].each { |x, y| cells[y][x] = "building" }
    { width: 16, height: 10, cells: cells, start_points: [ [ 8, 5 ] ] }
  end

  def tokens
    [ { id: 1, label: "Maëlle", x: 5, y: 4, kind: "player" }, { id: 2, label: "Oren", x: 9, y: 6, kind: "player" },
      { id: 3, label: "Selka", x: 4, y: 6, kind: "player" }, { id: 4, label: "Brann", x: 7, y: 5, kind: "player" },
      { id: 5, label: "Loup des brumes", x: 7, y: 2, kind: "hostile" } ]
  end

  # What a player's map holds: the state of every cell, as the server projects
  # it (visible around the connected players, seen where they have been, unseen
  # elsewhere). Computed here for the example only.
  def fog(watchers: [ [ 5, 4 ], [ 9, 6 ] ])
    Array.new(10) do |y|
      Array.new(16) do |x|
        distance = watchers.map { |wx, wy| Math.hypot(x - wx, y - wy) }.min
        distance <= 3.5 ? "visible" : (distance <= 5.5 ? "seen" : "unseen")
      end
    end
  end

  # The fog comparison: the same map seen by the game master (everything, with the
  # Ashen Warden hidden in the dungeon) and by a player. The comparison opens on a divider
  # at 60 % of the width that cuts the dungeon in two and leaves the visible ground around
  # the group on both sides. The player's states come from the real shadowcasting: visible
  # around the connected pawns (base radius 4), seen around the places the group came
  # through, unseen elsewhere; cells never seen carry no kind and pawns outside the
  # visible cells are not sent.
  FOG_RADIUS = 4
  FOG_WIDTH = 40
  FOG_HEIGHT = 30
  FOG_SEED = 84
  FOG_CONNECTED = [ [ 19, 18 ], [ 20, 20 ], [ 21, 17 ] ].freeze
  FOG_TRAIL = [ [ 4, 23 ], [ 8, 21 ], [ 11, 19 ], [ 14, 18 ] ].freeze
  FOG_SPLIT = 0.6
  WARDEN = { id: 6, label: "Gardien de cendre", x: 27, y: 5, kind: "hostile" }.freeze

  # The map of the comparison, 40 x 30, seen from high above. The ground comes from the real
  # procedural generator (forest ambiance, fixed seed): its cell-by-cell draw is only noise,
  # so one majority pass merges it into groves and clearings. The village (south-west), the
  # footpath to the camp and the dungeon (walls, one door, behind the trees) are placed on it.
  def fog_map
    cells = forest_ground
    carve_footpath(cells)
    (18..31).each { |column| [ 1, 9 ].each { |row| cells[row][column] = "wall" } }
    (2..8).each { |row| [ 18, 31 ].each { |column| cells[row][column] = "wall" } }
    (19..30).each { |column| (2..8).each { |row| cells[row][column] = "empty" if cells[row][column] == "terrain" } }
    cells[9][26] = "empty"
    (22..25).each { |row| (2..6).each { |column| cells[row][column] = "city" } }
    [ [ 8, 24 ], [ 9, 24 ], [ 8, 25 ], [ 9, 25 ], [ 11, 22 ], [ 7, 27 ], [ 3, 27 ] ].each { |x, y| cells[y][x] = "building" }
    { width: FOG_WIDTH, height: FOG_HEIGHT, cells: cells }
  end

  # The generator's forest, smoothed into patches.
  def forest_ground
    cells = MapGen::Generator.call(width: FOG_WIDTH, height: FOG_HEIGHT, ambiance: "forest", cities: 0, density: 0, seed: FOG_SEED).cells
    smooth(cells)
  end

  # A cell becomes terrain when most of its 3 x 3 neighbourhood is terrain.
  def smooth(cells)
    cells.each_with_index.map do |row, y|
      row.each_index.map do |x|
        around = (-1..1).flat_map { |dy| (-1..1).map { |dx| cells.dig(y + dy, x + dx) if (y + dy).between?(0, FOG_HEIGHT - 1) && (x + dx).between?(0, FOG_WIDTH - 1) } }
        around.compact.count("terrain") * 2 > around.compact.size ? "terrain" : "empty"
      end
    end
  end

  # The footpath from the village to the camp: open ground through the grove.
  def carve_footpath(cells)
    [ [ 7, 23 ], [ 8, 22 ], [ 10, 21 ], [ 12, 20 ], [ 14, 19 ], [ 16, 19 ], [ 18, 19 ] ].each do |x, y|
      cells[y][x] = "empty"
      cells[y + 1][x] = "empty"
    end
  end

  def fog_view(role)
    map = fog_map
    grid = Fog::CellsGrid.new(map[:cells])
    visible = shadow_cells(grid, FOG_CONNECTED)
    seen = shadow_cells(grid, FOG_TRAIL) - visible
    return { map: map, tokens: fog_tokens } if role == "gm"

    states = Array.new(FOG_HEIGHT) { |y| Array.new(FOG_WIDTH) { |x| cell_state([ x, y ], visible, seen) } }
    cells = map[:cells].each_with_index.map { |row, y| row.each_with_index.map { |kind, x| states[y][x] == "unseen" ? nil : kind } }
    { map: map.merge(cells: cells, fog: states), tokens: fog_tokens.select { |token| visible.include?([ token[:x], token[:y] ]) } }
  end

  def fog_tokens
    group = [ { id: 1, label: "Maëlle", x: 19, y: 18, kind: "player" }, { id: 2, label: "Oren", x: 21, y: 17, kind: "player" },
              { id: 3, label: "Selka", x: 20, y: 20, kind: "player" }, { id: 4, label: "Brann", x: 16, y: 17, kind: "player" },
              { id: 5, label: "Loup des brumes", x: 17, y: 14, kind: "hostile" } ]
    group + [ WARDEN.dup ]
  end

  def shadow_cells(grid, origins)
    Fog::SymmetricShadowcasting.visible_union(grid: grid, sources: origins.map { |origin| { origin: origin, radius: FOG_RADIUS } })
  end

  def cell_state(cell, visible, seen)
    return "visible" if visible.include?(cell)

    seen.include?(cell) ? "seen" : "unseen"
  end

  # Sessions of the planning, relative to today at 20:30 (Paris).
  def sessions(now: Time.current)
    Time.use_zone("Europe/Paris") do
      base = now.in_time_zone.beginning_of_day + 20.hours + 30.minutes
      [ session(1, base + 4.days, "gm", PARTY_NAME, "at_gm_home", counts: [ 2, 1, 0, 1 ], members: valmorne_members),
        session(2, base + 7.days, "player", "Le Pacte du Sel", "online", own_status: "present", counts: [ 3, 0, 1, 0 ]),
        session(3, base + 11.days, "player", "La Marche des Neuf Portes", "online", counts: [ 1, 1, 0, 2 ]) ]
    end
  end

  def session(id, time, role, name, location, counts:, own_status: nil, members: [])
    present, maybe, absent, none = counts
    { id: id, starts_at: time.utc.iso8601, duration_minutes: 180, location: location, location_details: nil, role: role,
      own_status: own_status, party: { id: id, name: name },
      counts: { present: present, maybe: maybe, absent: absent, no_response: none }, members: members }
  end

  def valmorne_members
    [ { readable_id: "VAL-1", pseudo: "Maëlle", status: "present" }, { readable_id: "VAL-2", pseudo: "Oren", status: "present" },
      { readable_id: "VAL-3", pseudo: "Selka", status: "maybe" }, { readable_id: "VAL-4", pseudo: "Brann", status: nil } ]
  end

  # Messages of the cable of the TV screen: the party, its public map and pawns, the latest rolls, the turn order.
  def tv_state
    { event: "initial_state", party: { name: PARTY_NAME, mode: "combat" }, map: map.except(:start_points).merge(fog: fog),
      tokens: tokens, rolls: tv_rolls, initiative: { round: 1, participants: initiative(round: 1).map { |p| p.except(:hp) } } }
  end

  # Rolls as the server broadcasts them to the TV: Oren typed the result of his own d20.
  def tv_rolls
    [ tv_roll(1, "Oren", 12, "physical") ]
  end

  def tv_roll(id, author, value, mode)
    { event: "dice_rolled", id: id, mode: mode, author: author, author_dice_style: { color: "accent", finish: "mat" },
      composition: [ { sides: 20, count: 1 } ], modifier: 3, advantage: "none", advantage_sides: nil,
      dice: [ { sides: 20, value: value, kept: true } ], total: value + 3, critical: nil, created_at: "2026-12-12T20:45:00Z" }
  end
end

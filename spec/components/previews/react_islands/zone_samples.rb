module ReactIslands
  # Example data of the area attack previews. Texts of the interface come from
  # config/locales/fr.yml (library_zones); pawns and maps are made up.
  module ZoneSamples
    WEAPON_RANGE = 5

    module_function

    def labels(page)
      texts = I18n.t("library_zones").to_h
      texts.slice(:cells, :shapes).merge(texts.fetch(page))
    end

    # One scene per shape, on a 9 x 7 piece of map.
    def scenes
      [
        scene("cell", 0, aim: [ 6, 3 ], pawns: [ [ "Goule", "hostile", 6, 3 ], [ "Rôdeur", "hostile", 7, 4 ] ]),
        scene("cross", 2, aim: [ 5, 3 ], pawns: [ [ "Goule", "hostile", 5, 1 ], [ "Rôdeur", "hostile", 7, 3 ], [ "Orhil", "npc", 6, 4 ] ]),
        scene("circle", 2, aim: [ 5, 3 ], pawns: [ [ "Goule", "hostile", 5, 2 ], [ "Rôdeur", "hostile", 7, 4 ], [ "Braise", "player", 7, 1 ] ]),
        scene("line", 5, direction: "e", pawns: [ [ "Goule", "hostile", 3, 3 ], [ "Rôdeur", "hostile", 5, 3 ], [ "Braise", "player", 4, 2 ] ]),
        scene("cone", 3, direction: "e", pawns: [ [ "Goule", "hostile", 3, 2 ], [ "Rôdeur", "hostile", 4, 4 ], [ "Braise", "player", 2, 2 ] ])
      ]
    end

    # The same attacks on open ground, then next to a wall that stops them.
    def walls
      pawns = [ [ "Goule", "hostile", 4, 2 ], [ "Rôdeur", "hostile", 6, 3 ] ]
      wall = { "wall" => (1..5).map { |y| [ 5, y ] } }
      [ { shape: "circle", size: 2, aim: [ 4, 3 ] }, { shape: "cone", size: 4 } ].flat_map do |attack|
        [ {}, wall ].map do |features|
          kind = features.empty? ? "open" : "walled"
          scene(attack[:shape], attack[:size], aim: attack[:aim], pawns: pawns, features: features).merge(caption: "#{attack[:shape]}_#{kind}")
        end
      end
    end

    def scene(shape, size, pawns:, aim: nil, direction: "e", features: {})
      attacker = { x: 1, y: 3 }
      ground = map(9, 7, features)
      { shape: shape, size: size, direction: direction, range: WEAPON_RANGE, map: ground, origin: attacker,
        aim: point(aim || attacker.values), cells: touched(ground, shape, size, attacker.values, aim: aim, direction: direction), tokens: tokens([ [ "Nessa", "player", *attacker.values ], *pawns ]) }
    end

    # The circle read strictly beside the rounded one, on an empty piece of map.
    def comparison
      centre = [ 3, 3 ]
      { map: map(7, 7), shape: "circle", size: 2, origin: point(centre), aim: point(centre), direction: "e", range: 0,
        cells: touched(map(7, 7), "circle", 2, centre, aim: centre) }
    end

    # Cells touched by an attack, walls included, by the rule of the game.
    def touched(ground, shape, size, origin, aim: nil, direction: "e")
      Rules::AreaShapes.cells(shape: shape, size: size, grid: Fog::CellsGrid.new(ground[:cells]), origin: origin, aim: aim, direction: direction)
    end

    # Every attack of the playground: "<shape>-<size>" => { "<x>,<y>" or
    # direction => cell numbers, row by row }.
    def playground_effects
      ground = playground_map
      attacker = playground_tokens.first.values_at(:x, :y)
      Rules::AreaShapes::SIZES.flat_map { |shape, sizes| sizes.map { |size| [ shape, size ] } }.to_h do |shape, size|
        effects = aims_of(shape, ground, attacker).to_h do |key, aim|
          [ key, touched(ground, shape, size, attacker, **aim).map { |x, y| y * ground[:width] + x } ]
        end
        [ "#{shape}-#{size}", effects ]
      end
    end

    # Every direction, or every cell within range of the weapon.
    def aims_of(shape, ground, attacker)
      return Rules::AreaShapes::DIRECTIONS.keys.index_with { |name| { direction: name } } if Rules::AreaShapes.directional?(shape)

      cells = (0...ground[:width]).to_a.product((0...ground[:height]).to_a)
      cells.select { |cell| Rules::Movement.distance(attacker, cell) <= WEAPON_RANGE }.to_h { |cell| [ cell.join(","), { aim: cell } ] }
    end

    # A 16 x 11 piece of map: a wall next to the fight, a ruined
    # house, two groves and a hut.
    def playground_map
      map(16, 11,
          "wall" => [ [ 8, 3 ], [ 8, 4 ], [ 8, 5 ], [ 5, 7 ], [ 6, 7 ], [ 10, 1 ], [ 11, 1 ], [ 12, 1 ], [ 13, 1 ], [ 10, 2 ], [ 13, 2 ], [ 13, 3 ] ],
          "terrain" => [ [ 0, 0 ], [ 1, 0 ], [ 0, 1 ], [ 2, 9 ], [ 1, 10 ], [ 2, 10 ], [ 3, 10 ], [ 14, 9 ], [ 15, 9 ], [ 15, 10 ] ],
          "building" => [ [ 5, 0 ], [ 6, 0 ] ])
    end

    # The first pawn attacks; the others stand close enough to be caught together.
    def playground_tokens
      tokens([
        [ "Nessa", "player", 4, 5 ], [ "Braise", "player", 6, 4 ], [ "Kaelen", "player", 3, 7 ], [ "Orhil", "npc", 9, 8 ],
        [ "Goule", "hostile", 7, 5 ], [ "Rôdeur", "hostile", 9, 4 ], [ "Molosse", "hostile", 7, 2 ], [ "Brute", "hostile", 11, 5 ]
      ])
    end

    def point((x, y))
      { x: x, y: y }
    end

    def tokens(rows)
      rows.each_with_index.map { |(name, kind, x, y), index| { id: index + 1, name: name, kind: kind, x: x, y: y, mine: index.zero? } }
    end

    # Open ground of +width+ x +height+ cells, then the listed cells by kind.
    def map(width, height, features = {})
      cells = Array.new(height) { Array.new(width, "empty") }
      features.each { |kind, places| places.each { |x, y| cells[y][x] = kind } }
      { width: width, height: height, cells: cells }
    end
  end
end

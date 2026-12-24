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

    # One scene per proposed shape, on a 9 x 7 piece of map.
    def scenes
      [
        scene("cell", 0, aim: [ 6, 3 ], pawns: [ [ "Goule", "hostile", 6, 3 ], [ "Rôdeur", "hostile", 7, 4 ] ]),
        scene("cross", 2, aim: [ 5, 3 ], pawns: [ [ "Goule", "hostile", 5, 1 ], [ "Rôdeur", "hostile", 7, 3 ], [ "Orhil", "npc", 6, 4 ] ]),
        scene("circle", 2, aim: [ 5, 3 ], pawns: [ [ "Goule", "hostile", 5, 2 ], [ "Rôdeur", "hostile", 7, 4 ], [ "Braise", "player", 7, 1 ] ]),
        scene("line", 5, direction: "e", pawns: [ [ "Goule", "hostile", 3, 3 ], [ "Rôdeur", "hostile", 5, 3 ], [ "Braise", "player", 4, 2 ] ]),
        scene("cone", 3, direction: "e", pawns: [ [ "Goule", "hostile", 3, 2 ], [ "Rôdeur", "hostile", 4, 4 ], [ "Braise", "player", 2, 2 ] ]),
        scene("ring", 2, aim: [ 5, 3 ], pawns: [ [ "Goule", "hostile", 4, 1 ], [ "Rôdeur", "hostile", 7, 3 ], [ "Braise", "player", 5, 3 ] ], optional: true)
      ]
    end

    def scene(shape, size, pawns:, aim: nil, direction: "e", optional: false)
      attacker = { x: 1, y: 3 }
      { shape: shape, size: size, direction: direction, range: WEAPON_RANGE, optional: optional, map: map(9, 7),
        origin: attacker, aim: point(aim || attacker.values), tokens: tokens([ [ "Nessa", "player", *attacker.values ], *pawns ]) }
    end

    # The circle read strictly beside the rounded one, on an empty piece of map.
    def comparison
      { map: map(7, 7), centre: { x: 3, y: 3 }, size: 2 }
    end

    # A 16 x 11 piece of map: a ruined house, two groves and a hut.
    def playground_map
      map(16, 11,
          "wall" => [ [ 10, 1 ], [ 11, 1 ], [ 12, 1 ], [ 13, 1 ], [ 10, 2 ], [ 13, 2 ], [ 13, 3 ] ],
          "terrain" => [ [ 0, 0 ], [ 1, 0 ], [ 0, 1 ], [ 2, 9 ], [ 1, 10 ], [ 2, 10 ], [ 3, 10 ], [ 14, 9 ], [ 15, 9 ], [ 15, 10 ] ],
          "building" => [ [ 5, 0 ], [ 6, 0 ] ])
    end

    # The first pawn attacks; the others stand close enough to be caught together.
    def playground_tokens
      tokens([
        [ "Nessa", "player", 4, 5 ], [ "Braise", "player", 6, 4 ], [ "Kaelen", "player", 3, 7 ], [ "Orhil", "npc", 9, 8 ],
        [ "Goule", "hostile", 7, 5 ], [ "Rôdeur", "hostile", 8, 6 ], [ "Molosse", "hostile", 7, 2 ], [ "Brute", "hostile", 11, 5 ]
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

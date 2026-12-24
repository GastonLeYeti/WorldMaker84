module Rules
  # Movement on the grid during a combat: a participant moves at most
  # CELLS_PER_TURN cells per turn, a diagonal step counting for one cell
  # (docs/combat.md, "Déplacement"). Pure Ruby, no database.
  module Movement
    CELLS_PER_TURN = 6
    # Farthest a player places his pawn from its start cell (placement phase).
    PLACEMENT_CELLS = 6
    NEIGHBOURS = ([ -1, 0, 1 ].product([ -1, 0, 1 ]) - [ [ 0, 0 ] ]).freeze

    module_function

    # Grid distance between two [x, y] cells: the larger of |dx| and |dy|.
    def distance(from, to)
      [ (to[0] - from[0]).abs, (to[1] - from[1]).abs ].max
    end

    # Cells reached from +from+ with at most +steps+ steps, with the number of
    # steps of the shortest way: { [x, y] => cost }. Walls (grid.opaque?) and
    # +blocked+ cells are never crossed, +occupied+ cells are crossed without
    # stopping on them; +from+ is not in the result. The search never goes
    # beyond +steps+, so its cost does not depend on the size of the map.
    def reachable(grid:, from:, steps:, blocked: [], occupied: [])
      visited = Set.new(blocked) << from
      costs = {}
      edge = [ from ]
      (1..steps).each do |cost|
        edge = next_cells(grid, edge, visited)
        edge.each { |cell| costs[cell] = cost }
      end
      costs.except(*occupied)
    end

    # The free cells next to the +edge+, marked as visited.
    def next_cells(grid, edge, visited)
      edge.flat_map { |x, y| NEIGHBOURS.map { |dx, dy| [ x + dx, y + dy ] } }
          .select { |cell| inside?(grid, cell) && !grid.opaque?(*cell) && visited.add?(cell) }
    end

    def inside?(grid, cell) = cell[0].between?(0, grid.width - 1) && cell[1].between?(0, grid.height - 1)

    private_class_method :next_cells, :inside?
  end
end

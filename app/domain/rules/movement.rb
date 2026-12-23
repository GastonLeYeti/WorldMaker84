module Rules
  # Movement on the grid during a combat: a participant moves at most
  # CELLS_PER_TURN cells per turn, a diagonal step counting for one cell
  # (docs/combat.md, "Déplacement"). Pure Ruby, no database.
  module Movement
    CELLS_PER_TURN = 6

    module_function

    # Grid distance between two [x, y] cells: the larger of |dx| and |dy|.
    def distance(from, to)
      [ (to[0] - from[0]).abs, (to[1] - from[1]).abs ].max
    end
  end
end

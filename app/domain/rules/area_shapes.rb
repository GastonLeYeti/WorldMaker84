module Rules
  # Cells touched by an area weapon (docs/combat.md, « Formes de zone »). Pure
  # Ruby, no database. `grid` is the port of Fog::SymmetricShadowcasting.
  #
  # A cell, a cross and a circle are laid on the aimed cell, their origin of
  # effect. A line and a cone start from the attacker, who is spared, towards
  # one of the eight directions. A cell is touched only when no wall separates
  # it from the origin of effect, with the same sight as the fog of war.
  module AreaShapes
    # Sizes allowed for each shape: branch, radius or length in cells.
    SIZES = { "cell" => [ 0 ].freeze, "cross" => [ 1, 2, 3 ].freeze, "circle" => [ 1, 2, 3 ].freeze,
              "line" => [ 3, 5, 7 ].freeze, "cone" => [ 2, 3, 4 ].freeze }.freeze
    # Shapes starting from the attacker instead of an aimed cell.
    DIRECTIONAL = %w[line cone].freeze
    # [dx, dy] of each direction, y growing downwards.
    DIRECTIONS = { "n" => [ 0, -1 ], "ne" => [ 1, -1 ], "e" => [ 1, 0 ], "se" => [ 1, 1 ],
                   "s" => [ 0, 1 ], "sw" => [ -1, 1 ], "w" => [ -1, 0 ], "nw" => [ -1, -1 ] }.freeze

    module_function

    def directional?(shape) = DIRECTIONAL.include?(shape)

    # Touched [x, y] cells, inside the grid, walls excluded.
    def cells(shape:, size:, grid:, origin:, aim: nil, direction: nil)
      raise ArgumentError, "unknown shape or size" unless SIZES.fetch(shape, []).include?(size)

      source = directional?(shape) ? origin : aim
      # The sight is worked out before looking for a wall on the source, so that
      # the time of an answer does not tell that one stands there.
      lit = lit_cells(grid, source, size)
      return [] if grid.opaque?(*source)

      offsets(shape, size, direction).map { |dx, dy| [ source[0] + dx, source[1] + dy ] }
                                     .select { |cell| lit.include?(cell) && !grid.opaque?(*cell) }
    end

    # Cells no wall separates from +source+. The reach of the fog is Euclidean:
    # twice the size covers the corner of every shape.
    def lit_cells(grid, source, size)
      Fog::SymmetricShadowcasting.visible_cells(grid: grid, origin: source, radius: size * 2)
    end

    # Offsets of the shape around its origin of effect.
    def offsets(shape, size, direction)
      case shape
      when "cell" then [ [ 0, 0 ] ]
      when "cross" then square(size).select { |dx, dy| dx.zero? || dy.zero? }
      # The extra unit rounds the circle: radius 1 is a 3 x 3 square.
      when "circle" then square(size).select { |dx, dy| dx * dx + dy * dy <= size * size + 1 }
      when "line" then line(size, DIRECTIONS.fetch(direction))
      when "cone" then cone(size, DIRECTIONS.fetch(direction))
      end
    end

    # Every offset of the square of the given half-side.
    def square(half) = (-half..half).to_a.product((-half..half).to_a)

    def line(size, step) = (1..size).map { |depth| step.map { |delta| delta * depth } }

    # A diagonal cone is a square block; a straight one widens by two cells at
    # each step away from the attacker.
    def cone(size, step)
      dx, dy = step
      return (1..size).to_a.product((1..size).to_a).map { |x, y| [ x * dx, y * dy ] } unless dx.zero? || dy.zero?

      (1..size).flat_map do |depth|
        ((1 - depth)..(depth - 1)).map { |side| [ dx * depth + dy * side, dy * depth + dx * side ] }
      end
    end

    private_class_method :lit_cells, :offsets, :square, :line, :cone
  end
end

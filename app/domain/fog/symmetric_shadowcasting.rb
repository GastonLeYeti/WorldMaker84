module Fog
  # Field of view on a square grid, computed with Albert Ford's symmetric
  # shadowcasting (https://www.albertford.com/shadowcasting/): if a cell A sees
  # a floor cell B, then B sees A. Walls and obstacles block sight; a wall lit
  # by the origin is itself visible, the cells behind it are not.
  #
  # Pure Ruby, no database. The grid is a port answering:
  #   width, height   -> grid size in cells
  #   opaque?(x, y)   -> true when the cell blocks sight
  # Coordinates are zero-based [x, y] pairs, x = column, y = row.
  #
  # The radius is always given by the caller (this module never picks a vision
  # value). Distance is Euclidean: a cell is in reach when
  # dx² + dy² <= radius², computed on integers.
  module SymmetricShadowcasting
    # The four quadrants scanned around the origin. Each maps a cell expressed
    # as (depth, column) in the quadrant to a [dx, dy] offset on the grid.
    QUADRANTS = [
      ->(depth, col) { [ col, -depth ] },  # north
      ->(depth, col) { [ col, depth ] },   # south
      ->(depth, col) { [ depth, col ] },   # east
      ->(depth, col) { [ -depth, col ] }   # west
    ].freeze

    HALF = Rational(1, 2)

    # One row of a quadrant scan: its depth from the origin and the slopes
    # bounding the part of it that is still lit.
    Row = Struct.new(:depth, :start_slope, :end_slope) do
      # Column indexes of the cells covered by the row.
      def columns
        min_col = (depth * start_slope + HALF).floor
        max_col = (depth * end_slope - HALF).ceil
        (min_col..max_col)
      end

      # The row one step further from the origin, with the same slopes.
      def next_row
        Row.new(depth + 1, start_slope, end_slope)
      end

      # True when the centre of the cell lies within the lit part of the row,
      # the condition that keeps visibility symmetric for floor cells.
      def symmetric?(col)
        col >= depth * start_slope && col <= depth * end_slope
      end
    end

    module_function

    # Cells visible from origin within radius, as a Set of [x, y] pairs.
    # Raises ArgumentError on an invalid grid, an origin outside the grid or a
    # radius that is not a non-negative Integer.
    def visible_cells(grid:, origin:, radius:)
      validate_grid!(grid)
      validate_source!(grid, origin, radius)
      compute(grid, origin, radius)
    end

    # Cells visible from at least one source, as a Set of [x, y] pairs.
    # sources: [{ origin: [x, y], radius: Integer }, ...], each with its own
    # radius. Every source is validated before any field of view is computed.
    def visible_union(grid:, sources:)
      validate_grid!(grid)
      raise ArgumentError, "sources must be an Array" unless sources.is_a?(Array)

      sources.each { |source| validate_source!(grid, *source_values(source)) }
      sources.each_with_object(Set.new) do |source, cells|
        cells.merge(compute(grid, *source_values(source)))
      end
    end

    # Runs the four quadrant scans for an already validated source.
    def compute(grid, origin, radius)
      visible = Set[origin.dup]
      return visible if radius.zero?

      QUADRANTS.each do |transform|
        Scan.new(grid, origin, radius, transform, visible).run
      end
      visible
    end

    # Extracts [origin, radius] from a source hash.
    def source_values(source)
      raise ArgumentError, "each source must be a Hash with :origin and :radius" unless source.is_a?(Hash)

      [ source.fetch(:origin) { raise ArgumentError, "source without :origin" },
        source.fetch(:radius) { raise ArgumentError, "source without :radius" } ]
    end

    # Checks that the grid answers the port with a positive size.
    def validate_grid!(grid)
      unless %i[width height opaque?].all? { |method| grid.respond_to?(method) }
        raise ArgumentError, "grid must answer width, height and opaque?(x, y)"
      end
      return if positive_integer?(grid.width) && positive_integer?(grid.height)

      raise ArgumentError, "grid width and height must be positive integers"
    end

    # Checks that origin is an [x, y] cell of the grid and radius a
    # non-negative Integer.
    def validate_source!(grid, origin, radius)
      unless origin.is_a?(Array) && origin.size == 2 && origin.all?(Integer)
        raise ArgumentError, "origin must be an [x, y] pair of integers"
      end
      raise ArgumentError, "origin #{origin.inspect} is outside the grid" unless inside?(grid, *origin)
      raise ArgumentError, "radius must be a non-negative integer" unless radius.is_a?(Integer) && radius >= 0
    end

    # True when [x, y] lies on the grid.
    def inside?(grid, x, y)
      x.between?(0, grid.width - 1) && y.between?(0, grid.height - 1)
    end

    # True for an Integer strictly greater than zero.
    def positive_integer?(value)
      value.is_a?(Integer) && value.positive?
    end

    # One quadrant scan. Rows are processed from an explicit stack rather than
    # by recursion, so a large radius cannot exhaust the call stack.
    class Scan
      def initialize(grid, origin, radius, transform, visible)
        @grid = grid
        @origin = origin
        @radius = radius
        @transform = transform
        @visible = visible
      end

      # Scans every lit row of the quadrant, marking visible cells.
      def run
        rows = [ Row.new(1, Rational(-1), Rational(1)) ]
        rows.concat(scan_row(rows.pop)) until rows.empty?
      end

      private

      # Marks the visible cells of a row and returns the rows to scan next:
      # one per stretch of floor, stopping once the radius is reached.
      def scan_row(row)
        deeper = row.depth < @radius
        next_rows = []
        previous = nil
        row.columns.each do |col|
          wall = wall?(row.depth, col)
          reveal(row.depth, col) if wall || row.symmetric?(col)
          row.start_slope = slope(row.depth, col) if previous == :wall && !wall
          next_rows << closed_row(row, col) if deeper && previous == :floor && wall
          previous = wall ? :wall : :floor
        end
        next_rows << row.next_row if deeper && previous == :floor
        next_rows
      end

      # The next row, its lit part ending where the wall at col begins.
      def closed_row(row, col)
        next_row = row.next_row
        next_row.end_slope = slope(row.depth, col)
        next_row
      end

      # Grid coordinates of a quadrant cell.
      def cell(depth, col)
        dx, dy = @transform.call(depth, col)
        [ @origin[0] + dx, @origin[1] + dy ]
      end

      # True when the cell blocks sight; cells outside the grid block sight.
      def wall?(depth, col)
        x, y = cell(depth, col)
        !SymmetricShadowcasting.inside?(@grid, x, y) || @grid.opaque?(x, y)
      end

      # Marks the cell visible when it is on the grid and within the radius.
      def reveal(depth, col)
        return if depth * depth + col * col > @radius * @radius

        x, y = cell(depth, col)
        @visible << [ x, y ] if SymmetricShadowcasting.inside?(@grid, x, y)
      end

      # Slope of the left edge of a cell, as an exact Rational.
      def slope(depth, col)
        Rational(2 * col - 1, 2 * depth)
      end
    end
  end
end

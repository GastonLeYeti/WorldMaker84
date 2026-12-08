# A test double for the grid port of the field-of-view service: a square grid
# drawn as ASCII rows, "#" for a cell that blocks sight (wall or obstacle) and
# any other character for an open cell.
#
# It answers the port expected by Fog::SymmetricShadowcasting:
#   width, height          -> grid size in cells
#   opaque?(x, y)          -> true when the cell blocks sight
# Coordinates are [x, y], zero-based, x = column, y = row (row 0 on top).
class AsciiGrid
  attr_reader :width, :height

  # Builds a grid from rows such as "..#..".
  def self.parse(*rows)
    new(rows.flatten)
  end

  # Builds an open grid of the given size, then marks the listed cells as walls.
  def self.open(width:, height:, walls: [])
    rows = Array.new(height) { "." * width }
    walls.each { |(x, y)| rows[y][x] = "#" }
    new(rows)
  end

  def initialize(rows)
    @rows = rows.map(&:dup)
    @height = @rows.size
    @width = @rows.first.size
    raise ArgumentError, "AsciiGrid rows must all have the same width" unless @rows.all? { |row| row.size == @width }
  end

  # True when the cell blocks sight. A cell outside the grid blocks sight too,
  # so the double never wraps a negative index around to the other edge.
  def opaque?(x, y)
    return true unless inside?(x, y)

    @rows[y][x] == "#"
  end

  # True when [x, y] lies on the grid.
  def inside?(x, y)
    x.between?(0, width - 1) && y.between?(0, height - 1)
  end

  # Every cell of the grid, as [x, y] pairs.
  def cells
    (0...height).flat_map { |y| (0...width).map { |x| [ x, y ] } }
  end
end

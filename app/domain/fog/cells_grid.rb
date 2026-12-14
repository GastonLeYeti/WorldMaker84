module Fog
  # Grid port of Fog::SymmetricShadowcasting over the cells of a map
  # (cells[y][x], kind names): only a "wall" blocks the sight; terrain, city
  # and building do not.
  class CellsGrid
    OPAQUE_KIND = "wall".freeze

    attr_reader :width, :height

    def initialize(cells)
      @cells = cells
      @height = cells.size
      @width = cells.first.size
    end

    # True when the cell blocks sight; a cell off the grid does too.
    def opaque?(x, y)
      return true unless x.between?(0, width - 1) && y.between?(0, height - 1)

      @cells[y][x] == OPAQUE_KIND
    end
  end
end

require "rails_helper"

# Acceptance specs for the field of view (Trello: "Champ de vision par
# shadowcasting sur la grille : murs et obstacles bloquent, rayon en paramètre").
#
# Contract expected from the implementation (pure Ruby, no database, app/domain/,
# ADR-06 Fog::SymmetricShadowcasting):
#
#   Fog::SymmetricShadowcasting.visible_cells(grid:, origin:, radius:)
#     -> enumerable of [x, y] cells visible from origin (Set or Array)
#
#   Fog::SymmetricShadowcasting.visible_union(grid:, sources:)
#     sources: [{ origin: [x, y], radius: Integer }, ...]
#     -> enumerable of [x, y] cells visible from at least one source
#
#   grid is the grid port: anything answering #width, #height and
#   #opaque?(x, y) (spec/support/ascii_grid.rb). Coordinates are zero-based
#   [x, y]. Invalid input raises ArgumentError (or a subclass).
#
# The radius is always a parameter: these specs never assume a base value.
# The distance metric is not specified by the ticket, so the radius examples
# only assert what every usual metric agrees on: a cell within 3 steps along
# the axes (Manhattan distance <= 3) is in reach, a cell more than 3 cells away
# on either axis (Chebyshev distance > 3) is out of reach.
RSpec.describe "Field of view" do
  # Visible cells as a plain array, whatever collection the service returns.
  def visible(grid, origin, radius)
    Fog::SymmetricShadowcasting.visible_cells(grid: grid, origin: origin, radius: radius).to_a
  end

  # Union of visible cells as a plain array.
  def visible_union(grid, sources)
    Fog::SymmetricShadowcasting.visible_union(grid: grid, sources: sources).to_a
  end

  def chebyshev(cell, origin)
    [ (cell[0] - origin[0]).abs, (cell[1] - origin[1]).abs ].max
  end

  def manhattan(cell, origin)
    (cell[0] - origin[0]).abs + (cell[1] - origin[1]).abs
  end

  describe "criterion 1: given a wall between the origin and a cell behind it, when the field of " \
           "view is computed with a large enough radius, then the cell behind the wall is not " \
           "visible while the wall itself is" do
    let(:origin) { [ 2, 5 ] }

    it "hides the cell behind the wall and shows the wall" do
      grid = AsciiGrid.open(width: 11, height: 11, walls: [ [ 4, 5 ] ])
      cells = visible(grid, origin, 8)

      expect(cells).to include([ 4, 5 ])
      expect(cells).not_to include([ 5, 5 ])
      expect(cells).not_to include([ 6, 5 ])
    end

    it "shows that same cell when the wall is removed (control)" do
      grid = AsciiGrid.open(width: 11, height: 11)

      expect(visible(grid, origin, 8)).to include([ 6, 5 ])
    end

    it "treats an obstacle like a wall, along a column (vertical sight line)" do
      grid = AsciiGrid.open(width: 11, height: 11, walls: [ [ 5, 4 ] ])
      cells = visible(grid, [ 5, 1 ], 8)

      expect(cells).to include([ 5, 4 ])
      expect(cells).not_to include([ 5, 6 ])
      expect(cells).not_to include([ 5, 9 ])
    end

    it "sees nothing beyond a wall spanning the whole grid, but sees the wall facing the origin" do
      grid = AsciiGrid.parse(
        "....#......",
        "....#......",
        "....#......",
        "....#......",
        "....#......",
        "....#......",
        "....#......"
      )
      cells = visible(grid, [ 1, 3 ], 20)

      expect(cells).to include([ 4, 3 ])
      expect(cells.select { |(x, _y)| x > 4 }).to be_empty
    end

    it "sees every open cell of an open room when nothing blocks sight" do
      grid = AsciiGrid.open(width: 7, height: 5)

      expect(visible(grid, [ 3, 2 ], 10)).to match_array(grid.cells)
    end
  end

  describe "criterion 2: given a radius of 0, then a radius of 3, on an empty 11 by 11 grid, when " \
           "computed from the centre, then radius 0 gives only the origin cell and radius 3 gives " \
           "no cell more than 3 cells away from the origin" do
    let(:grid) { AsciiGrid.open(width: 11, height: 11) }
    let(:centre) { [ 5, 5 ] }

    it "gives only the origin cell with a radius of 0" do
      expect(visible(grid, centre, 0)).to eq([ centre ])
    end

    it "gives no cell more than 3 cells away from the origin with a radius of 3" do
      far = visible(grid, centre, 3).select { |cell| chebyshev(cell, centre) > 3 }

      expect(far).to be_empty
    end

    it "includes the origin and every cell within 3 steps along the axes with a radius of 3" do
      near = grid.cells.select { |cell| manhattan(cell, centre) <= 3 }

      expect(visible(grid, centre, 3)).to include(*near)
    end

    it "includes the cells exactly 3 cells away in the four directions with a radius of 3" do
      expect(visible(grid, centre, 3)).to include([ 8, 5 ], [ 2, 5 ], [ 5, 8 ], [ 5, 2 ])
    end

    it "never returns a cell outside the grid, even with a radius larger than the grid" do
      outside = visible(grid, [ 0, 0 ], 50).reject { |(x, y)| grid.inside?(x, y) }

      expect(outside).to be_empty
    end

    it "returns each visible cell once" do
      cells = visible(grid, centre, 3)

      expect(cells.uniq.size).to eq(cells.size)
    end
  end

  describe "criterion 3: given an origin outside the grid or a negative radius, when computed, then " \
           "the request is rejected with an input error and no field of view is produced" do
    let(:grid) { AsciiGrid.open(width: 11, height: 11) }

    [ [ -1, 5 ], [ 5, -1 ], [ 11, 5 ], [ 5, 11 ], [ 11, 11 ] ].each do |origin|
      it "rejects the origin #{origin.inspect} outside an 11 by 11 grid" do
        expect { visible(grid, origin, 3) }.to raise_error(ArgumentError)
      end
    end

    [ -1, -5 ].each do |radius|
      it "rejects a radius of #{radius}" do
        expect { visible(grid, [ 5, 5 ], radius) }.to raise_error(ArgumentError)
      end
    end

    it "rejects a union in which one source is outside the grid" do
      sources = [ { origin: [ 5, 5 ], radius: 3 }, { origin: [ 12, 0 ], radius: 3 } ]

      expect { visible_union(grid, sources) }.to raise_error(ArgumentError)
    end

    it "rejects a union in which one source has a negative radius" do
      sources = [ { origin: [ 5, 5 ], radius: 3 }, { origin: [ 1, 1 ], radius: -1 } ]

      expect { visible_union(grid, sources) }.to raise_error(ArgumentError)
    end
  end

  describe "criterion 4: given two distant origins on the same grid, when the union of the fields " \
           "of view is computed, then the result holds exactly the cells visible from either " \
           "origin, without duplicates" do
    let(:grid) { AsciiGrid.open(width: 21, height: 11, walls: [ [ 4, 5 ], [ 16, 3 ] ]) }
    let(:west) { { origin: [ 2, 5 ], radius: 4 } }
    let(:east) { { origin: [ 18, 4 ], radius: 3 } }

    def expected_union(*sources)
      sources.flat_map { |source| visible(grid, source[:origin], source[:radius]) }.uniq
    end

    it "holds exactly the cells visible from one origin or the other" do
      expect(visible_union(grid, [ west, east ])).to match_array(expected_union(west, east))
    end

    it "holds cells seen by only one of the two origins" do
      cells = visible_union(grid, [ west, east ])

      expect(cells).to include([ 0, 5 ], [ 20, 4 ])
    end

    it "keeps a cell hidden when neither origin sees it" do
      expect(visible_union(grid, [ west, east ])).not_to include([ 6, 5 ], [ 10, 5 ])
    end

    it "applies each source's own radius" do
      cells = visible_union(grid, [ west, east ])

      expect(cells).to include([ 2, 1 ])
      expect(cells).not_to include([ 18, 0 ])
    end

    it "returns each cell once when the two fields of view overlap" do
      near = { origin: [ 8, 5 ], radius: 4 }
      other = { origin: [ 10, 5 ], radius: 4 }
      cells = visible_union(grid, [ near, other ])

      expect(cells.uniq.size).to eq(cells.size)
      expect(cells).to match_array(expected_union(near, other))
    end
  end
end

require "rails_helper"

# Unit specs for implementation choices of Fog::SymmetricShadowcasting that the
# acceptance specs (field_of_view_spec.rb) deliberately leave open.
RSpec.describe Fog::SymmetricShadowcasting do
  def visible(grid, origin, radius)
    described_class.visible_cells(grid: grid, origin: origin, radius: radius)
  end

  describe "distance metric" do
    let(:grid) { AsciiGrid.open(width: 11, height: 11) }

    it "is Euclidean: dx² + dy² <= radius²" do
      cells = visible(grid, [ 5, 5 ], 3)

      expect(cells).to include([ 7, 7 ])     # 4 + 4 = 8 <= 9
      expect(cells).not_to include([ 8, 7 ]) # 9 + 4 = 13 > 9
      expect(cells.size).to eq(29)
    end
  end

  describe "symmetry" do
    it "lets a floor cell see the origin whenever the origin sees it" do
      generator = Random.new(84)
      rows = Array.new(15) { Array.new(20) { generator.rand < 0.25 ? "#" : "." }.join }
      grid = AsciiGrid.parse(rows)
      floors = grid.cells.reject { |(x, y)| grid.opaque?(x, y) }

      asymmetric = floors.flat_map do |a|
        visible(grid, a, 30).select { |b| !grid.opaque?(*b) && !visible(grid, b, 30).include?(a) }
      end

      expect(asymmetric).to be_empty
    end
  end

  describe "input validation" do
    let(:grid) { AsciiGrid.open(width: 5, height: 5) }

    it "rejects a grid that does not answer the port" do
      expect { visible(Object.new, [ 0, 0 ], 1) }.to raise_error(ArgumentError, /grid/)
    end

    it "rejects a radius that is not an Integer" do
      expect { visible(grid, [ 0, 0 ], 2.5) }.to raise_error(ArgumentError, /radius/)
    end

    it "rejects an origin that is not an [x, y] pair of integers" do
      expect { visible(grid, [ 1 ], 1) }.to raise_error(ArgumentError, /origin/)
    end

    it "rejects a source without a radius" do
      expect do
        described_class.visible_union(grid: grid, sources: [ { origin: [ 0, 0 ] } ])
      end.to raise_error(ArgumentError, /radius/)
    end

    it "returns an empty set for an empty list of sources" do
      expect(described_class.visible_union(grid: grid, sources: [])).to be_empty
    end
  end
end

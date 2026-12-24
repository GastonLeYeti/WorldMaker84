require "rails_helper"

# Acceptance (tactical combat), "Formes de zone": same cells as the validated
# geometry of the interface (attacker in [10, 10], aim three cells to the
# east), and a wall stops the effect.
# Contract: spec/support/tactical_combat_helpers.rb.
RSpec.describe "Rules::AreaShapes" do
  let(:shapes) { "Rules::AreaShapes".constantize }
  let(:origin) { [ 10, 10 ] }

  def touched(shape, size, aim: [ 13, 10 ], direction: "e", walls: [], from: origin)
    grid = AsciiGrid.open(width: 21, height: 21, walls: walls)
    aimed = %w[line cone].include?(shape) ? { direction: direction } : { aim: aim }
    shapes.cells(shape: shape, size: size, grid: grid, origin: from, **aimed).to_a
  end

  it "knows the shapes and their sizes, the ring excluded" do
    expect(shapes::SIZES).to eq("cell" => [ 0 ], "cross" => [ 1, 2, 3 ], "circle" => [ 1, 2, 3 ],
                                "line" => [ 3, 5, 7 ], "cone" => [ 2, 3, 4 ])
  end

  { "cell" => { 0 => 1 }, "cross" => { 1 => 5, 2 => 9, 3 => 13 }, "circle" => { 1 => 9, 2 => 21, 3 => 37 },
    "line" => { 3 => 3, 5 => 5, 7 => 7 }, "cone" => { 2 => 4, 3 => 9, 4 => 16 } }.each do |shape, counts|
    it "touches #{counts.values.join(', ')} cells with a #{shape} of size #{counts.keys.join(', ')}" do
      expect(counts.keys.to_h { |size| [ size, touched(shape, size).uniq.size ] }).to eq(counts)
    end
  end

  it "lays the cell, the cross and the circle on the aimed cell, rounding the circle from radius 2" do
    expect(touched("cell", 0)).to eq([ [ 13, 10 ] ])
    expect(touched("cross", 1)).to contain_exactly([ 13, 10 ], [ 12, 10 ], [ 14, 10 ], [ 13, 9 ], [ 13, 11 ])
    expect(touched("circle", 1)).to include([ 14, 11 ])
    expect(touched("circle", 2)).to include([ 15, 11 ])
    expect(touched("circle", 2)).not_to include([ 15, 12 ])
  end

  { "n" => [ 0, -1 ], "ne" => [ 1, -1 ], "e" => [ 1, 0 ], "se" => [ 1, 1 ],
    "s" => [ 0, 1 ], "sw" => [ -1, 1 ], "w" => [ -1, 0 ], "nw" => [ -1, -1 ] }.each do |name, (dx, dy)|
    it "starts the line and the cone from the attacker, who is spared, towards #{name}" do
      expect(touched("line", 3, direction: name)).to match_array((1..3).map { |step| [ 10 + step * dx, 10 + step * dy ] })
      cone = touched("cone", 3, direction: name)
      expect(cone.size).to eq(9)
      expect(cone).to include([ 10 + 3 * dx, 10 + 3 * dy ])
      expect(cone).not_to include(origin)
    end
  end

  it "opens a straight cone by two cells per step and makes a diagonal one a square block" do
    expect(touched("cone", 2, direction: "e")).to contain_exactly([ 11, 10 ], [ 12, 9 ], [ 12, 10 ], [ 12, 11 ])
    expect(touched("cone", 2, direction: "se")).to contain_exactly([ 11, 11 ], [ 12, 11 ], [ 11, 12 ], [ 12, 12 ])
  end

  it "keeps only the cells of the map" do
    expect(touched("circle", 1, aim: [ 0, 0 ])).to contain_exactly([ 0, 0 ], [ 1, 0 ], [ 0, 1 ], [ 1, 1 ])
    expect(touched("line", 5, from: [ 18, 10 ])).to contain_exactly([ 19, 10 ], [ 20, 10 ])
  end

  describe "a wall stops the effect" do
    it "stops the line before the wall" do
      expect(touched("line", 5, walls: [ [ 13, 10 ] ])).to contain_exactly([ 11, 10 ], [ 12, 10 ])
    end

    it "spares the branch of the cross behind the wall only" do
      cells = touched("cross", 3, walls: [ [ 14, 10 ] ])

      expect(cells).not_to include([ 14, 10 ], [ 15, 10 ], [ 16, 10 ])
      expect(cells).to include([ 10, 10 ], [ 13, 7 ], [ 13, 13 ])
    end

    it "spares everything beyond a long wall for the circle" do
      wall = (0..20).map { |y| [ 14, y ] }

      expect(touched("circle", 3, walls: wall)).to match_array(touched("circle", 3).select { |x, _| x < 14 })
    end

    it "spares the cell of the cone behind the wall and keeps its sides" do
      cells = touched("cone", 3, walls: [ [ 12, 10 ] ])

      expect(cells).not_to include([ 12, 10 ], [ 13, 10 ])
      expect(cells).to include([ 11, 10 ], [ 12, 9 ], [ 12, 11 ], [ 13, 8 ], [ 13, 12 ])
    end

    it "measures the wall from the aimed cell, not from the attacker" do
      expect(touched("circle", 1, walls: [ [ 11, 10 ] ]).size).to eq(9)
    end

    it "touches nothing when the aimed cell is a wall" do
      expect(touched("circle", 1, walls: [ [ 13, 10 ] ])).to be_empty
    end
  end
end

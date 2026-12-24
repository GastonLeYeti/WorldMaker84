require "rails_helper"

# Acceptance (tactical combat), "Cases accessibles": what a fighter reaches with
# the cells left, walls, occupied cells and edges of the map included.
# Contract: spec/support/tactical_combat_helpers.rb.
RSpec.describe Rules::Movement, ".reachable" do
  def reachable(rows, from:, steps:, **obstacles)
    described_class.reachable(grid: AsciiGrid.parse(*rows), from: from, steps: steps, **obstacles)
  end

  it "counts one cell per step, diagonal included, and leaves the start cell out" do
    result = reachable([ "....." ] * 5, from: [ 2, 2 ], steps: 2)

    expect(result.size).to eq(24)
    expect(result).to include([ 3, 3 ] => 1, [ 4, 4 ] => 2, [ 0, 1 ] => 2)
    expect(result).not_to have_key([ 2, 2 ])
  end

  it "stops at the edges of the map" do
    expect(reachable([ "...", "..." ], from: [ 0, 0 ], steps: 6).keys)
      .to contain_exactly([ 1, 0 ], [ 2, 0 ], [ 0, 1 ], [ 1, 1 ], [ 2, 1 ])
  end

  it "gives nothing without any cell left" do
    expect(reachable([ "..." ], from: [ 1, 0 ], steps: 0)).to be_empty
  end

  it "goes round a wall and counts the whole path" do
    rows = [ ".#.", ".#.", "..." ]

    expect(reachable(rows, from: [ 0, 0 ], steps: 6)).to include([ 2, 0 ] => 4)
    expect(reachable(rows, from: [ 0, 0 ], steps: 3).keys).to contain_exactly([ 0, 1 ], [ 0, 2 ], [ 1, 2 ], [ 2, 1 ], [ 2, 2 ])
  end

  it "crosses an occupied cell without stopping on it, and never crosses a blocked one" do
    expect(reachable([ "......" ], from: [ 0, 0 ], steps: 6, occupied: [ [ 1, 0 ] ], blocked: [ [ 4, 0 ] ]))
      .to eq([ 2, 0 ] => 2, [ 3, 0 ] => 3)
  end
end

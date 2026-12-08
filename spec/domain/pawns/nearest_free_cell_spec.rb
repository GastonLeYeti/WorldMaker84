require "rails_helper"

RSpec.describe Pawns::NearestFreeCell do
  let(:cells) { Array.new(3) { Array.new(4, "empty") } }

  it "returns the start point when it is free" do
    expect(described_class.call(cells: cells, start: [ 1, 1 ], taken: [])).to eq([ 1, 1 ])
  end

  it "prefers an orthogonal neighbour, upper row first, then left column" do
    expect(described_class.call(cells: cells, start: [ 1, 1 ], taken: [ [ 1, 1 ] ])).to eq([ 1, 0 ])
  end

  it "skips walls and taken cells" do
    cells[0][1] = "wall"
    taken = [ [ 1, 1 ], [ 0, 1 ] ]
    expect(described_class.call(cells: cells, start: [ 1, 1 ], taken: taken)).to eq([ 2, 1 ])
  end

  it "returns nil when no cell is left" do
    taken = (0..3).to_a.product((0..2).to_a)
    expect(described_class.call(cells: cells, start: [ 0, 0 ], taken: taken)).to be_nil
  end
end

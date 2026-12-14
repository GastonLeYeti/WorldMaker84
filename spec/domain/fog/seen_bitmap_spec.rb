require "rails_helper"

RSpec.describe Fog::SeenBitmap do
  let(:grid) { { width: 10, height: 10 } }

  it "starts empty: no cell is seen" do
    expect(described_class.seen?("", width: 10, x: 3, y: 4)).to be(false)
  end

  it "records the merged cells and nothing else" do
    bitmap = described_class.merge("", **grid, cells: [ [ 3, 4 ], [ 9, 9 ] ])

    expect(described_class.seen?(bitmap, width: 10, x: 3, y: 4)).to be(true)
    expect(described_class.seen?(bitmap, width: 10, x: 9, y: 9)).to be(true)
    expect(described_class.seen?(bitmap, width: 10, x: 4, y: 3)).to be(false)
  end

  it "only grows: merging more cells keeps the earlier ones" do
    first = described_class.merge("", **grid, cells: [ [ 1, 1 ] ])
    second = described_class.merge(first, **grid, cells: [ [ 2, 2 ] ])

    expect([ [ 1, 1 ], [ 2, 2 ] ]).to all(satisfy { |x, y| described_class.seen?(second, width: 10, x: x, y: y) })
  end
end

RSpec.describe PartyVision, ".refresh_history" do
  it "keeps the cells seen by a concurrent writer (the merge works on the stored value)" do
    map = create(:map_state, width: 10, height: 10, cells: Array.new(10) { Array.new(10, "empty") })
    stale = MapState.find(map.id)
    described_class.refresh_history(map)
    map.with_lock { map.update_columns(seen_cells: Fog::SeenBitmap.merge(map.seen_cells, width: 10, height: 10, cells: [ [ 5, 5 ] ])) }

    stale.with_lock { stale.update_columns(seen_cells: Fog::SeenBitmap.merge(stale.seen_cells, width: 10, height: 10, cells: [ [ 6, 6 ] ])) }

    stored = MapState.find(map.id).seen_cells
    expect([ [ 5, 5 ], [ 6, 6 ] ]).to all(satisfy { |x, y| Fog::SeenBitmap.seen?(stored, width: 10, x: x, y: y) })
  end
end

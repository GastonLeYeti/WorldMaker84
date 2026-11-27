require "rails_helper"

# Acceptance (ticket "Modèle de carte"): a party has one square grid whose cells
# carry a kind, plus the pawns' start point. Contract:
# spec/support/map_state_helpers.rb.
RSpec.describe "MapState (data model)", type: :map_model do
  let(:party) { create(:party) }

  describe "a valid map written then read back" do
    let(:width) { 20 }
    let(:height) { 15 }
    let(:cells) do
      grid_with(width, height, { [ 0, 0 ] => :city, [ 19, 14 ] => :city, [ 5, 5 ] => :wall, [ 6, 5 ] => :terrain,
                                 [ 10, 7 ] => :building })
    end

    it "keeps dimensions, cell kinds and start point identical (20 x 15, 2 cities, 1 start point)" do
      map = build_map(party, width: width, height: height, cells: cells, start_points: [ [ 3, 2 ] ])
      map.save!

      reloaded = MapState.find(map.id)
      expect(reloaded.party_id).to eq(party.id)
      expect([ reloaded.width, reloaded.height ]).to eq([ 20, 15 ])
      expect(normalized_cells(reloaded)).to eq(cells)
      expect(normalized_starts(reloaded)).to eq([ [ 3, 2 ] ])
    end

    it "accepts every cell kind of the contract (empty, terrain, wall, city, building)" do
      expect(kinds.length).to eq(5)
      expect(kinds.map { |key| key.match?(/empty|vide/) }.count(true)).to eq(1)
      expect(kinds.map { |key| key.match?(/wall|mur/) }.count(true)).to eq(1)
      expect(kinds.map { |key| key.match?(/city|ville/) }.count(true)).to eq(1)
      expect(kinds.map { |key| key.match?(/building|batiment|bâtiment/) }.count(true)).to eq(1)
      expect(kinds.map { |key| key.match?(/terrain/) }.count(true)).to eq(1)
    end

    it "accepts a start point on a non-wall cell (control for the wall refusal)" do
      map = build_map(party, cells: grid_with(6, 4, { [ 1, 1 ] => :wall }), start_points: [ [ 2, 1 ] ])

      expect(map).to be_valid
    end
  end

  describe "a map that breaks an invariant is refused by validation and nothing is written" do
    it "refuses three cities" do
      cells = grid_with(6, 4, { [ 0, 0 ] => :city, [ 1, 0 ] => :city, [ 2, 0 ] => :city })

      expect(refused_without_writing?(build_map(party, cells: cells))).to be(true)
    end

    it "accepts exactly two cities (the limit)" do
      cells = grid_with(6, 4, { [ 0, 0 ] => :city, [ 1, 0 ] => :city })

      expect(build_map(party, cells: cells)).to be_valid
    end

    it "refuses two start points" do
      expect(refused_without_writing?(build_map(party, start_points: [ [ 0, 0 ], [ 1, 1 ] ]))).to be(true)
    end

    it "refuses a row beyond the declared height (a cell outside the grid)" do
      cells = grid(6, 5)

      expect(refused_without_writing?(build_map(party, width: 6, height: 4, cells: cells))).to be(true)
    end

    it "refuses a column beyond the declared width (a cell outside the grid)" do
      cells = grid(7, 4)

      expect(refused_without_writing?(build_map(party, width: 6, height: 4, cells: cells))).to be(true)
    end

    it "refuses a null width" do
      expect(refused_without_writing?(build_map(party, width: 0, height: 4, cells: []))).to be(true)
    end

    it "refuses a null height" do
      expect(refused_without_writing?(build_map(party, width: 6, height: 0, cells: []))).to be(true)
    end

    it "refuses an unknown cell kind" do
      cells = grid(6, 4).tap { |rows| rows[0][0] = "lava_lake" }

      expect(refused_without_writing?(build_map(party, cells: cells))).to be(true)
    end

    it "reports the refusal as validation errors, not as an exception" do
      map = build_map(party, start_points: [ [ 0, 0 ], [ 1, 1 ] ])

      expect(map.valid?).to be(false)
      expect(map.errors).not_to be_empty
    end
  end

  describe "the start point cannot lie on a wall" do
    it "refuses a start point placed on a wall cell, with a validation error" do
      map = build_map(party, cells: grid_with(6, 4, { [ 2, 1 ] => :wall }), start_points: [ [ 2, 1 ] ])

      expect(map.valid?).to be(false)
      expect(map.errors).not_to be_empty
      expect(refused_without_writing?(map)).to be(true)
    end

    it "refuses it too when the cell is turned into a wall afterwards" do
      map = build_map(party, start_points: [ [ 2, 1 ] ]).tap(&:save!)
      map.cells = grid_with(6, 4, { [ 2, 1 ] => :wall })

      expect(map.save).to be(false)
      expect(MapState.find(map.id).start_points.map { |point| point.map(&:to_i) }).to eq([ [ 2, 1 ] ])
    end
  end

  describe "one principal map per party" do
    before { create(:map_state, party: party) }

    it "refuses a second principal map for the same party through the model" do
      expect(refused_without_writing?(build_map(party))).to be(true)
    end

    it "refuses it through the database too (direct insertion, validations skipped)" do
      expect { save_skipping_validations(build_map(party)) }.to raise_error(ActiveRecord::RecordNotUnique)
      expect(MapState.where(party_id: party.id).count).to eq(1)
    end

    it "does not prevent another party from having its own map" do
      expect(build_map(create(:party))).to be_valid
    end
  end

  describe "belongs to a party" do
    it "cannot exist without a party" do
      expect(refused_without_writing?(build_map(nil))).to be(true)
    end

    it "is declared with a foreign key to parties" do
      foreign_keys = ActiveRecord::Base.connection.foreign_keys(:map_states)

      expect(foreign_keys.map(&:to_table)).to include("parties")
    end
  end
end

require "rails_helper"

# Acceptance (Trello MSMF2kjj, criteria 3 and 4): creating a sheet puts its
# pawn on the start point of the map of the party, or on the nearest free cell
# when the start point is taken, never on a wall nor on a taken cell.
# Contract: spec/factories/token_positions.rb.
#
# The ticket does not fix the distance used for "nearest" (orthogonal steps,
# diagonal steps or walk around walls): the layouts below leave a single free
# cell at distance 1 whatever the distance, and the general case only checks
# that no pawn lands on a wall, a taken cell or outside the grid.
RSpec.describe "Initial placement of the pawns", type: :map_model do
  let(:party) { create(:party) }
  let(:start) { [ 2, 1 ] }

  def pawn_of(character) = TokenPosition.find_by(character_id: character.id)
  def cell_of(character) = pawn_of(character)&.then { |token| [ token.x, token.y ] }

  def save_map(cells:, width: 6, height: 4, start_points: [ start ])
    build_map(party, width: width, height: height, cells: cells, start_points: start_points).tap(&:save!)
  end

  describe "criterion 3: the start point of the map is free" do
    let!(:map) { save_map(cells: grid(6, 4)) }

    it "puts the pawn of a new sheet on the start point" do
      character = create(:character, party: party)

      expect(pawn_of(character)).to be_present
      expect(pawn_of(character).map_state_id).to eq(map.id)
      expect(cell_of(character)).to eq(start)
    end

    it "creates exactly one pawn for the sheet" do
      character = create(:character, party: party)

      expect(TokenPosition.where(character_id: character.id).count).to eq(1)
    end

    it "does not put a pawn on the map of another party" do
      create(:character)

      expect(TokenPosition.where(map_state_id: map.id).count).to eq(0)
    end
  end

  describe "criterion 4: the start point is already taken" do
    # Around the start [2, 1], every neighbour (diagonals included) is a wall
    # but [3, 1]: the single free cell at distance 1, whatever the distance.
    let(:walls) { [ [ 1, 0 ], [ 2, 0 ], [ 3, 0 ], [ 1, 1 ], [ 1, 2 ], [ 2, 2 ], [ 3, 2 ] ] }
    let!(:map) { save_map(cells: grid_with(6, 4, walls.index_with { :wall })) }
    let!(:first) { create(:character, party: party) }

    it "keeps the first pawn on the start point (control)" do
      expect(cell_of(first)).to eq(start)
    end

    it "puts the pawn of a second sheet on the nearest free cell" do
      second = create(:character, party: party)

      expect(cell_of(second)).to eq([ 3, 1 ])
      expect(pawn_of(second).map_state_id).to eq(map.id)
    end

    it "never puts it on a wall nor on the taken start point" do
      second = create(:character, party: party)

      expect(walls).not_to include(cell_of(second))
      expect(cell_of(second)).not_to eq(start)
    end
  end

  describe "criterion 4: many sheets around a start point hemmed in by walls" do
    let(:walls) { [ [ 1, 0 ], [ 2, 0 ], [ 1, 1 ], [ 3, 2 ], [ 0, 3 ], [ 4, 0 ], [ 4, 1 ] ] }
    let!(:map) { save_map(cells: grid_with(6, 4, walls.index_with { :wall })) }

    it "gives every pawn its own non-wall cell inside the grid" do
      characters = Array.new(8) { create(:character, party: party) }
      cells = characters.map { |character| cell_of(character) }

      expect(cells).to all(be_present)
      expect(cells.uniq.size).to eq(8)
      expect(cells & walls).to be_empty
      expect(cells).to all(satisfy { |(x, y)| x.between?(0, 5) && y.between?(0, 3) })
      expect(cells).to include(start)
    end
  end

  describe "a party with no start point to place the pawn on" do
    it "still creates the sheet when the party has no map" do
      expect { create(:character, party: party) }.to change(Character, :count).by(1)
    end

    it "still creates the sheet when the map has no start point yet" do
      save_map(cells: grid(6, 4), start_points: [])

      expect { create(:character, party: party) }.to change(Character, :count).by(1)
    end
  end
end

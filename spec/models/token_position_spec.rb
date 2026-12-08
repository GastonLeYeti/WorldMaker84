require "rails_helper"

# Acceptance (Trello MSMF2kjj, criterion 2): a pawn on a wall, outside the
# grid, or a second pawn for the same character is refused by validation, and
# the duplicate is refused by the database too (direct insertion). Contract:
# spec/factories/token_positions.rb.
RSpec.describe "TokenPosition (data model)", type: :map_model do
  let(:party) { create(:party) }
  # 6 x 4 open grid, a wall on [1, 1], no start point (no automatic placement).
  let(:map) { build_map(party, cells: grid_with(6, 4, { [ 1, 1 ] => :wall })).tap(&:save!) }
  let(:character) { create(:character, party: party) }

  def pawn(x, y, on: map, of: character) = TokenPosition.new(map_state: on, character: of, x: x, y: y)

  # True when saving the pawn is refused by validation and writes nothing.
  def refused_without_writing?(token)
    before = TokenPosition.count
    saved = begin
      token.save
    rescue ActiveRecord::RecordInvalid, ActiveRecord::RecordNotSaved
      false
    end
    !saved && TokenPosition.count == before
  end

  def clear_pawns_of(*characters) = TokenPosition.where(character_id: characters.map(&:id)).delete_all

  before { clear_pawns_of(character) }

  describe "a valid pawn written then read back" do
    it "keeps its map, its character and its cell [x, y]" do
      token = pawn(4, 2)
      token.save!

      reloaded = TokenPosition.find(token.id)
      expect([ reloaded.map_state_id, reloaded.character_id, reloaded.x, reloaded.y ])
        .to eq([ map.id, character.id, 4, 2 ])
    end

    it "accepts the corner cells of the grid (control for the outside-grid refusal)" do
      expect(pawn(0, 0)).to be_valid
      expect(pawn(5, 3)).to be_valid
    end

    it "is built by the reusable factory" do
      token = create(:token_position)

      expect(token).to be_persisted
      expect(token.character.party_id).to eq(token.map_state.party_id)
    end
  end

  describe "criterion 2: a pawn placed on a wall is refused by a validation error" do
    it "refuses the pawn on the wall cell [1, 1] and writes nothing" do
      token = pawn(1, 1)

      expect(token).not_to be_valid
      expect(token.errors).not_to be_empty
      expect(refused_without_writing?(pawn(1, 1))).to be(true)
    end
  end

  describe "criterion 2: a pawn placed outside the grid is refused by a validation error" do
    {
      "one column beyond the width" => [ 6, 0 ],
      "one row beyond the height" => [ 0, 4 ],
      "a negative column" => [ -1, 0 ],
      "a negative row" => [ 0, -1 ],
      "far away" => [ 100, 100 ]
    }.each do |label, (x, y)|
      it "refuses #{label} ([#{x}, #{y}]) and writes nothing" do
        token = pawn(x, y)

        expect(token).not_to be_valid
        expect(token.errors).not_to be_empty
        expect(refused_without_writing?(pawn(x, y))).to be(true)
      end
    end

    it "refuses a missing cell" do
      expect(refused_without_writing?(pawn(nil, nil))).to be(true)
    end
  end

  describe "criterion 2: a second pawn for the same character is refused" do
    before { pawn(2, 2).save! }

    it "refuses it by a validation error and writes nothing" do
      second = pawn(3, 2)

      expect(second).not_to be_valid
      expect(second.errors).not_to be_empty
      expect(refused_without_writing?(pawn(3, 2))).to be(true)
    end

    it "refuses it in the database on a direct insertion (unique index on the character)" do
      expect do
        ActiveRecord::Base.transaction(requires_new: true) do
          TokenPosition.insert!({ map_state_id: map.id, character_id: character.id, x: 3, y: 2 })
        end
      end.to raise_error(ActiveRecord::RecordNotUnique)

      expect(TokenPosition.where(character_id: character.id).count).to eq(1)
    end

    it "still accepts a pawn for another character of the party (control)" do
      other = create(:character, party: party)
      clear_pawns_of(other)

      expect(pawn(3, 2, of: other)).to be_valid
    end
  end

  describe "a pawn stays within its table" do
    it "refuses the pawn of a character of another party on this map" do
      foreign = create(:character)
      clear_pawns_of(foreign)

      expect(refused_without_writing?(pawn(3, 2, of: foreign))).to be(true)
    end
  end
end

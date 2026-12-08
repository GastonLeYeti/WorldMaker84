require "rails_helper"

# Acceptance (Trello qqNlRdYo), criteria 1 and 4 at the model and database
# level. Contract at the top of spec/support/token_cell_race_helpers.rb.
RSpec.describe "TokenPosition: a single pawn per cell", :token_cell_race, type: :model do
  let(:party) { create(:party, :ready) }
  let!(:map) { create(:map_state, party: party, width: 6, height: 4, start_points: [ [ 0, 0 ] ]) }

  # A pawn of a sheet of another party, written past every validation.
  def raw_pawn(x:, y:)
    TokenPosition.insert!({ map_state_id: map.id, character_id: create(:character).id, x: x, y: y })
  end

  def pawns_on(x, y) = TokenPosition.where(map_state_id: map.id, x: x, y: y).count

  describe "critère 1 : Étant donné deux pions d'une même carte et une case libre, Quand deux écritures concurrentes " \
           "visent cette case, Alors une seule pièce occupe la case en base et aucun doublon (map_state_id, x, y) " \
           "n'existe" do
    let!(:pawn_a) { create(:token_position, map_state: map, character: create(:character, party: party), x: 0, y: 0) }
    let!(:pawn_b) { create(:token_position, map_state: map, character: create(:character, party: party), x: 2, y: 0) }

    it "has a unique index on token_positions (map_state_id, x, y), without condition" do
      index = ActiveRecord::Base.connection.indexes(:token_positions).find do |candidate|
        candidate.columns.sort == %w[map_state_id x y]
      end

      expect(index).not_to be_nil, "missing index on token_positions (map_state_id, x, y)"
      expect(index.unique).to be(true)
      expect(index.where).to be_nil
    end

    it "lets the database refuse a second pawn inserted on a taken cell (insert!, no validation)" do
      expect do
        TokenPosition.transaction(requires_new: true) { raw_pawn(x: 2, y: 0) }
      end.to raise_error(ActiveRecord::RecordNotUnique)
      expect(pawns_on(2, 0)).to eq(1)
      expect(duplicate_cells).to be_empty
    end

    it "lets the database refuse a pawn moved onto a taken cell past the validations (update_columns)" do
      expect do
        TokenPosition.transaction(requires_new: true) { pawn_a.update_columns(x: 2, y: 0) }
      end.to raise_error(ActiveRecord::RecordNotUnique)
      expect(TokenPosition.find(pawn_a.id).attributes.values_at("x", "y")).to eq([ 0, 0 ])
      expect(duplicate_cells).to be_empty
    end

    it "keeps a single pawn on the cell when a rival writes it between the validation and the update" do
      rival = rival_takes_cell_after_validation { |record| record.id == pawn_a.id }

      # #update runs in its own savepoint (the example transaction is not joinable).
      begin
        pawn_a.update(x: 4, y: 3)
      rescue ActiveRecord::RecordNotUnique
        nil
      end

      expect(rival[:fired]).to be(true)
      expect(TokenPosition.find(pawn_a.id).attributes.values_at("x", "y")).to eq([ 0, 0 ])
      expect(pawns_on(4, 3)).to be <= 1
      expect(duplicate_cells).to be_empty
    end

    it "still lets two pawns of different maps share the same coordinates" do
      other_map = create(:map_state, party: create(:party, :ready))

      expect do
        TokenPosition.insert!({ map_state_id: other_map.id, character_id: create(:character).id, x: 2, y: 0 })
      end.not_to raise_error
    end
  end

  describe "critère 4 : Étant donné une case occupée par un pion, Quand une pose initiale (place_initial! ou " \
           "place_missing!) tente d'écrire cette case en concurrence, Alors le refus remonte à l'appelant comme " \
           "erreur de validation et aucun pion partiel n'est conservé pour la transaction" do
    # Sheets created before the map, so without a pawn.
    let(:map) { nil }
    let!(:first_sheet) { create(:character, party: party) }
    let!(:second_sheet) { create(:character, party: party) }
    let!(:late_map) { create(:map_state, party: party, width: 6, height: 4, start_points: [ [ 0, 0 ] ]) }

    def sheet_pawns = TokenPosition.where(character_id: [ first_sheet.id, second_sheet.id ])

    it "place_initial!: raises a validation error (ActiveRecord::RecordInvalid) when a rival takes the cell" do
      rival = rival_takes_cell_after_validation { |record| record.new_record? && record.character_id == first_sheet.id }

      expect do
        TokenPosition.transaction(requires_new: true) { TokenPosition.place_initial!(first_sheet) }
      end.to raise_error(ActiveRecord::RecordInvalid)
      expect(rival[:fired]).to be(true)
      expect(TokenPosition.where(character_id: first_sheet.id)).not_to exist
      expect(duplicate_cells).to be_empty
    end

    it "place_missing!: raises a validation error and keeps no pawn of the batch once the calling transaction " \
       "is rolled back" do
      rival = rival_takes_cell_after_validation { |record| record.new_record? && record.character_id == second_sheet.id }

      expect do
        TokenPosition.transaction(requires_new: true) { TokenPosition.place_missing!(late_map) }
      end.to raise_error(ActiveRecord::RecordInvalid)
      expect(rival[:fired]).to be(true)
      expect(sheet_pawns).not_to exist
      expect(duplicate_cells).to be_empty
    end

    it "place_missing!: never raises ActiveRecord::RecordNotUnique to its caller" do
      rival_takes_cell_after_validation { |record| record.new_record? && record.character_id == first_sheet.id }

      expect do
        TokenPosition.transaction(requires_new: true) { TokenPosition.place_missing!(late_map) }
      rescue ActiveRecord::RecordInvalid
        nil
      end.not_to raise_error
    end
  end
end

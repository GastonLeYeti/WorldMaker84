require "rails_helper"

# Acceptance specs for Trello 73d5YNFw: the placement service called by the
# save of the map (and later by the start point editor, VFfj8NtG), fixed by
# the acceptance specs as `TokenPosition.place_missing!(map_state)`. It gives a pawn to every
# sheet of the party of the map that has none, and leaves the others alone.
RSpec.describe "TokenPosition.place_missing! (initial placement of the sheets without pawn)", type: :model do
  let(:party) { create(:party, :ready) }

  # Sheets created before the map exists, so without a pawn.
  let!(:sheet_with_pawn) { create(:character, party: party) }
  let!(:sheet_without_pawn) { create(:character, party: party) }
  let!(:map) { create(:map_state, party: party, width: 6, height: 4, start_points: [ [ 0, 0 ] ]) }
  let!(:existing_pawn) { create(:token_position, map_state: map, character: sheet_with_pawn, x: 3, y: 2) }

  def pawn_snapshot = TokenPosition.order(:id).pluck(:id, :character_id, :x, :y)

  describe "Étant donné une fiche qui a déjà un pion / Quand le placement initial de la partie s'exécute une seconde " \
           "fois / Alors son pion ne change pas de case et aucun second pion n'est créé pour ce personnage" do
    it "does not move the existing pawn and places only the sheet without pawn, on the free start point" do
      TokenPosition.place_missing!(map)

      expect(existing_pawn.reload.attributes.values_at("x", "y")).to eq([ 3, 2 ])
      expect(TokenPosition.where(character: sheet_with_pawn).count).to eq(1)
      expect(TokenPosition.where(character: sheet_without_pawn).pluck(:x, :y)).to eq([ [ 0, 0 ] ])
    end

    it "changes nothing when it runs a second time" do
      TokenPosition.place_missing!(map)
      after_first_run = pawn_snapshot

      expect { TokenPosition.place_missing!(map) }.not_to change(TokenPosition, :count)
      expect(pawn_snapshot).to eq(after_first_run)
    end
  end

  describe "Étant donné une fiche d'une autre partie, sans pion / Quand le placement s'exécute pour la carte de la " \
           "partie courante / Alors aucun pion de l'autre partie n'est créé ni déplacé" do
    let!(:foreign_sheet) { create(:character, party: create(:party, :ready)) }

    it "never places a sheet of another party" do
      TokenPosition.place_missing!(map)

      expect(TokenPosition.where(character: foreign_sheet)).not_to exist
    end
  end
end

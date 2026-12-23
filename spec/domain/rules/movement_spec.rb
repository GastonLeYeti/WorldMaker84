require "rails_helper"

# Acceptance (combat, server side), section 5: in combat a character moves 6
# cells per turn, the distance being measured on the grid with a diagonal step
# worth one cell (docs/combat.md, "Déplacement"). Contract:
# spec/support/combat_helpers.rb.
RSpec.describe "Rules::Movement" do
  # Resolved inside the examples, so that a missing module fails the examples
  # instead of stopping the whole suite at load time.
  def described_module = Rules::Movement

  describe "section 5: 6 cells per turn" do
    it "allows 6 cells per turn" do
      expect(described_module::CELLS_PER_TURN).to eq(6)
    end
  end

  describe "section 5: distance on the grid, diagonal = 1" do
    {
      [ [ 0, 0 ], [ 0, 0 ] ] => 0,
      [ [ 0, 0 ], [ 4, 0 ] ] => 4,
      [ [ 2, 5 ], [ 2, 1 ] ] => 4,
      [ [ 0, 0 ], [ 3, 3 ] ] => 3,
      [ [ 1, 1 ], [ 4, 2 ] ] => 3,
      [ [ 5, 5 ], [ 1, 7 ] ] => 4
    }.each do |(from, to), distance|
      it "counts #{distance} cell(s) from #{from.inspect} to #{to.inspect}" do
        expect(described_module.distance(from, to)).to eq(distance)
      end
    end

    it "is symmetric" do
      expect(described_module.distance([ 7, 2 ], [ 1, 4 ])).to eq(described_module.distance([ 1, 4 ], [ 7, 2 ]))
    end
  end
end

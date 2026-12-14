require "rails_helper"

# Acceptance (Trello gcgAZVzP, decisions 8 and 9 of 11/12/2026): a roll mixes
# several die types within 10 dice at most; advantage / disadvantage bears on
# ONE die of a chosen type whose second throw counts in the cap; the server
# refuses a roll beyond 10 dice, even forged. Contract: spec/factories/dice_rolls.rb.
#
# Natural 20 / natural 1 (decision 29) are computed when a roll is thrown, not
# by the storage model: left to the ticket that creates rolls in a party.
RSpec.describe "DiceRoll composition, cap and advantage", type: :dice_roll_model do
  let(:party) { create(:party) }
  let(:author) { create(:user) }

  def attrs(**overrides) = roll_attributes(party: party, user: author, **overrides)

  def same_dice(sides, count, value) = Array.new(count) { die(sides, value) }

  describe "mixed composition (decision 9)" do
    it "accepts 1d20 + 2d6 with a modifier" do
      dice = [ die(20, 12), die(6, 3), die(6, 5) ]

      expect(accepted?(attrs(composition: [ group(20, 1), group(6, 2) ], dice: dice, modifier: 2, total: 22))).to be(true)
    end

    it "accepts every die type d4, d6, d8, d10, d12 and d20" do
      composition = [ 4, 6, 8, 10, 12, 20 ].map { |s| group(s, 1) }
      dice = [ 4, 6, 8, 10, 12, 20 ].map { |s| die(s, 2) }

      expect(accepted?(attrs(composition: composition, dice: dice, total: 12))).to be(true)
    end

    it "refuses a die type outside d4, d6, d8, d10, d12, d20" do
      expect(refused_without_writing?(attrs(composition: [ group(7, 1) ], dice: [ die(7, 3) ], total: 3))).to be(true)
    end

    it "refuses an empty composition and a group of zero dice" do
      expect(refused_without_writing?(attrs(composition: [], dice: [], total: 0))).to be(true)
      expect(refused_without_writing?(attrs(composition: [ group(20, 0) ], dice: [], total: 0))).to be(true)
    end

    it "refuses dice that do not match the composition" do
      expect(refused_without_writing?(attrs(composition: [ group(20, 1) ], dice: [ die(20, 5), die(20, 6) ], total: 11))).to be(true)
      expect(refused_without_writing?(attrs(composition: [ group(20, 1) ], dice: [ die(6, 5) ], total: 5))).to be(true)
    end

    it "refuses a face outside 1..sides (physical entry included)" do
      expect(refused_without_writing?(attrs(mode: "physical", dice: [ die(20, 21) ], total: 21))).to be(true)
      expect(refused_without_writing?(attrs(mode: "physical", dice: [ die(20, 0) ], total: 0))).to be(true)
    end

    it "refuses a total that is not the kept dice plus the modifier (derived value validated server side)" do
      expect(refused_without_writing?(attrs(modifier: 2, total: 99))).to be(true)
    end
  end

  describe "the cap of 10 dice (decision 9 and docs/systeme-de-des.md)" do
    %w[virtual physical].each do |mode|
      it "accepts exactly 10 dice in #{mode} mode" do
        expect(accepted?(attrs(mode: mode, composition: [ group(6, 10) ], dice: same_dice(6, 10, 3), total: 30))).to be(true)
      end

      it "refuses 11 dice in #{mode} mode, even forged, and writes nothing" do
        expect(refused_without_writing?(attrs(mode: mode, composition: [ group(6, 11) ], dice: same_dice(6, 11, 3), total: 33))).to be(true)
      end
    end

    it "counts the dice across the groups of a mixed roll" do
      composition = [ group(20, 3), group(6, 4), group(4, 4) ]
      dice = same_dice(20, 3, 10) + same_dice(6, 4, 3) + same_dice(4, 4, 2)

      expect(refused_without_writing?(attrs(composition: composition, dice: dice, total: 50))).to be(true)
    end
  end

  describe "advantage and disadvantage on one die of a chosen type (decision 8)" do
    it "accepts an advantage on the d20 of 1d20 + 2d6: the best of the two d20 is kept" do
      dice = [ die(20, 4, kept: false), die(20, 17), die(6, 3), die(6, 5) ]
      composition = [ group(20, 1), group(6, 2) ]

      expect(accepted?(attrs(composition: composition, advantage: "advantage", advantage_sides: 20, dice: dice, modifier: 1, total: 26))).to be(true)
    end

    it "accepts a disadvantage: the worst of the two is kept" do
      dice = [ die(20, 4), die(20, 17, kept: false) ]

      expect(accepted?(attrs(advantage: "disadvantage", advantage_sides: 20, dice: dice, total: 4))).to be(true)
    end

    it "accepts an advantage on a non-d20 type present in the composition" do
      dice = [ die(20, 8), die(6, 2, kept: false), die(6, 6) ]

      expect(accepted?(attrs(composition: [ group(20, 1), group(6, 1) ], advantage: "advantage", advantage_sides: 6, dice: dice, total: 14))).to be(true)
    end

    it "refuses an advantage that keeps the worst die" do
      dice = [ die(20, 4), die(20, 17, kept: false) ]

      expect(refused_without_writing?(attrs(advantage: "advantage", advantage_sides: 20, dice: dice, total: 4))).to be(true)
    end

    it "refuses a disadvantage that keeps the best die" do
      dice = [ die(20, 4, kept: false), die(20, 17) ]

      expect(refused_without_writing?(attrs(advantage: "disadvantage", advantage_sides: 20, dice: dice, total: 17))).to be(true)
    end

    it "refuses an advantage without a chosen die type" do
      dice = [ die(20, 4, kept: false), die(20, 17) ]

      expect(refused_without_writing?(attrs(advantage: "advantage", advantage_sides: nil, dice: dice, total: 17))).to be(true)
    end

    it "refuses an advantage on a die type absent from the roll" do
      dice = [ die(20, 14), die(8, 2, kept: false), die(8, 6) ]

      expect(refused_without_writing?(attrs(advantage: "advantage", advantage_sides: 8, dice: dice, total: 20))).to be(true)
    end

    it "refuses an advantage that throws more than one extra die" do
      dice = [ die(20, 4, kept: false), die(20, 9, kept: false), die(20, 17) ]

      expect(refused_without_writing?(attrs(advantage: "advantage", advantage_sides: 20, dice: dice, total: 17))).to be(true)
    end

    it "counts the second throw in the cap: 9 dice with advantage are accepted" do
      dice = same_dice(6, 8, 3) + [ die(6, 2, kept: false), die(6, 5) ]

      expect(accepted?(attrs(composition: [ group(6, 9) ], advantage: "advantage", advantage_sides: 6, dice: dice, total: 29))).to be(true)
    end

    it "counts the second throw in the cap: 10 dice with advantage (11 thrown) are refused" do
      dice = same_dice(6, 9, 3) + [ die(6, 2, kept: false), die(6, 5) ]

      expect(refused_without_writing?(attrs(composition: [ group(6, 10) ], advantage: "advantage", advantage_sides: 6, dice: dice, total: 32))).to be(true)
    end

    it "does not touch the other dice: the other dice of the roll are all kept" do
      dice = [ die(20, 4, kept: false), die(20, 17), die(6, 3, kept: false), die(6, 5) ]

      expect(refused_without_writing?(attrs(composition: [ group(20, 1), group(6, 2) ], advantage: "advantage", advantage_sides: 20,
                                            dice: dice, total: 22))).to be(true)
    end
  end
end

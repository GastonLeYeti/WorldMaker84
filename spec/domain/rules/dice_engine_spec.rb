require "rails_helper"

# Acceptance specs for the dice engine (Trello: "Moteur de dés : lancer de n dés
# (d4 à d20), d20 + modificateur, avantage / désavantage, graine injectable").
#
# Contract expected from the implementation (pure Ruby, no database, app/domain/):
#
#   Rules::Dice.roll(count:, sides:, modifier: 0, rng:)
#     -> result with #dice (Array<Integer>, every die drawn), #modifier, #total
#
#   Rules::Check.roll(modifier: 0, advantage: false, disadvantage: false, rng:)
#     -> result with #dice (every d20 drawn), #kept (the retained d20),
#        #modifier, #total (kept + modifier)
#
#   rng is the Rng port: anything answering #rand like Random / SecureRandom
#   (Random.new(seed) in tests). Invalid input raises ArgumentError (or a
#   subclass) before any die is drawn.
RSpec.describe "Dice engine" do
  supported_sides = [ 4, 6, 8, 10, 12, 20 ]

  describe "criterion 1: given an unknown die type (d7), a zero or negative number of dice, " \
           "or a non-integer modifier, when a roll is requested, " \
           "then it is rejected with an input error and no die is drawn" do
    let(:rng) { ScriptedRng.new }

    [ 7, 1, 2, 3, 100, 0, -6 ].each do |sides|
      it "rejects a d#{sides} without drawing any die" do
        expect { Rules::Dice.roll(count: 1, sides: sides, rng: rng) }.to raise_error(ArgumentError)
        expect(rng.draws).to eq(0)
      end
    end

    it "rejects a die type given as a string (\"d6\")" do
      expect { Rules::Dice.roll(count: 1, sides: "d6", rng: rng) }.to raise_error(ArgumentError)
      expect(rng.draws).to eq(0)
    end

    [ 0, -1, -3, 1.5, "2", nil ].each do |count|
      it "rejects a number of dice of #{count.inspect} without drawing any die" do
        expect { Rules::Dice.roll(count: count, sides: 6, rng: rng) }.to raise_error(ArgumentError)
        expect(rng.draws).to eq(0)
      end
    end

    [ 1.5, 2.0, "2", nil, Rational(1, 2) ].each do |modifier|
      it "rejects a modifier of #{modifier.inspect} on a dice roll without drawing any die" do
        expect { Rules::Dice.roll(count: 1, sides: 6, modifier: modifier, rng: rng) }
          .to raise_error(ArgumentError)
        expect(rng.draws).to eq(0)
      end

      it "rejects a modifier of #{modifier.inspect} on a d20 check without drawing any die" do
        expect { Rules::Check.roll(modifier: modifier, rng: rng) }.to raise_error(ArgumentError)
        expect(rng.draws).to eq(0)
      end
    end

    supported_sides.each do |sides|
      it "accepts a d#{sides}" do
        result = Rules::Dice.roll(count: 1, sides: sides, rng: Random.new(1))

        expect(result.dice.size).to eq(1)
      end
    end
  end

  describe "criterion 2: given a random source fixed to a seed, when 3d6 + 2 is rolled twice with " \
           "the same seed, then both results are identical, each die is between 1 and 6 and the " \
           "total is the sum of the three dice plus 2" do
    let(:first) { Rules::Dice.roll(count: 3, sides: 6, modifier: 2, rng: Random.new(84)) }
    let(:second) { Rules::Dice.roll(count: 3, sides: 6, modifier: 2, rng: Random.new(84)) }

    it "gives identical results for the same seed" do
      expect(second.dice).to eq(first.dice)
      expect(second.total).to eq(first.total)
    end

    it "draws three integer dice, each between 1 and 6" do
      expect(first.dice.size).to eq(3)
      expect(first.dice).to all(be_an(Integer).and(be_between(1, 6)))
    end

    it "totals the three dice plus the modifier, and exposes the modifier" do
      expect(first.modifier).to eq(2)
      expect(first.total).to eq(first.dice.sum + 2)
    end

    it "uses the injected source: scripted faces 1, 5, 6 give a total of 14" do
      result = Rules::Dice.roll(count: 3, sides: 6, modifier: 2, rng: ScriptedRng.new(1, 5, 6))

      expect(result.dice).to eq([ 1, 5, 6 ])
      expect(result.total).to eq(14)
    end

    it "adds a signed (negative) modifier" do
      result = Rules::Dice.roll(count: 2, sides: 8, modifier: -3, rng: ScriptedRng.new(2, 4))

      expect(result.total).to eq(3)
      expect(result.modifier).to eq(-3)
    end

    it "defaults the modifier to 0" do
      result = Rules::Dice.roll(count: 2, sides: 4, rng: ScriptedRng.new(3, 4))

      expect(result.modifier).to eq(0)
      expect(result.total).to eq(7)
    end

    it "makes the d20 check reproducible with the same seed as well" do
      first_check = Rules::Check.roll(modifier: 1, advantage: true, rng: Random.new(7))
      second_check = Rules::Check.roll(modifier: 1, advantage: true, rng: Random.new(7))

      expect(second_check.dice).to eq(first_check.dice)
      expect(second_check.total).to eq(first_check.total)
    end
  end

  describe "criterion 3: given a d20 check with advantage then one with disadvantage, two d20 drawn " \
           "at 4 and 17, when resolved, then advantage keeps 17, disadvantage keeps 4, and both " \
           "drawn dice stay visible in the result" do
    it "keeps 17 with advantage and shows both dice" do
      result = Rules::Check.roll(modifier: 0, advantage: true, rng: ScriptedRng.new(4, 17))

      expect(result.kept).to eq(17)
      expect(result.dice).to contain_exactly(4, 17)
      expect(result.total).to eq(17)
    end

    it "keeps 4 with disadvantage and shows both dice" do
      result = Rules::Check.roll(modifier: 0, disadvantage: true, rng: ScriptedRng.new(4, 17))

      expect(result.kept).to eq(4)
      expect(result.dice).to contain_exactly(4, 17)
      expect(result.total).to eq(4)
    end

    it "does not depend on the draw order (17 then 4)" do
      advantage = Rules::Check.roll(modifier: 0, advantage: true, rng: ScriptedRng.new(17, 4))
      disadvantage = Rules::Check.roll(modifier: 0, disadvantage: true, rng: ScriptedRng.new(17, 4))

      expect(advantage.kept).to eq(17)
      expect(disadvantage.kept).to eq(4)
    end

    it "adds the modifier to the kept die only (d20 + modifier)" do
      advantage = Rules::Check.roll(modifier: 3, advantage: true, rng: ScriptedRng.new(4, 17))
      disadvantage = Rules::Check.roll(modifier: -2, disadvantage: true, rng: ScriptedRng.new(4, 17))

      expect(advantage.total).to eq(20)
      expect(advantage.modifier).to eq(3)
      expect(disadvantage.total).to eq(2)
      expect(disadvantage.modifier).to eq(-2)
    end

    it "draws a single d20 for a plain check, kept as is" do
      rng = ScriptedRng.new(11)
      result = Rules::Check.roll(modifier: 2, rng: rng)

      expect(rng.draws).to eq(1)
      expect(result.dice).to eq([ 11 ])
      expect(result.kept).to eq(11)
      expect(result.total).to eq(13)
    end
  end

  describe "criterion 4: given a d20 check requested with both advantage and disadvantage, " \
           "when resolved, then they cancel out and a single d20 is drawn" do
    it "draws exactly one d20 and keeps it" do
      rng = ScriptedRng.new(9, 18)
      result = Rules::Check.roll(modifier: 1, advantage: true, disadvantage: true, rng: rng)

      expect(rng.draws).to eq(1)
      expect(result.dice).to eq([ 9 ])
      expect(result.kept).to eq(9)
      expect(result.total).to eq(10)
    end
  end

  describe "criterion 5: given 6,000 rolls of a d20 with varied seeds, when faces are counted, " \
           "then every face from 1 to 20 appears and no value outside that range is produced" do
    let(:faces) do
      (1..6_000).map { |seed| Rules::Dice.roll(count: 1, sides: 20, rng: Random.new(seed)).dice.first }
    end

    it "produces every face from 1 to 20" do
      expect(faces.uniq.sort).to eq((1..20).to_a)
    end

    it "never produces a value outside 1..20" do
      expect(faces).to all(be_an(Integer).and(be_between(1, 20)))
    end

    it "draws each face uniformly (each face within 200..400 of the expected 300)" do
      counts = faces.tally

      expect(counts.values).to all(be_between(200, 400))
    end

    it "keeps every d20 of a check within 1..20 as well" do
      kept = (1..2_000).map { |seed| Rules::Check.roll(modifier: 0, rng: Random.new(seed)).kept }

      expect(kept.uniq.sort).to eq((1..20).to_a)
    end

    supported_sides.each do |sides|
      it "draws every face of a d#{sides}, and only those" do
        rolled = (1..(sides * 60)).flat_map do |seed|
          Rules::Dice.roll(count: 1, sides: sides, rng: Random.new(seed)).dice
        end

        expect(rolled.uniq.sort).to eq((1..sides).to_a)
      end
    end
  end
end

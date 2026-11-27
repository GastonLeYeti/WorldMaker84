require "rails_helper"

# Acceptance specs for the dice cap (Trello SWhIkc5Y: "Moteur de dés : plafond
# de 10 dés par lancer dans Rules::Dice (règle de jeu)").
#
# Game rule decided by the client on 13/10/2026: at most 10 dice per roll.
# Contract: Rules::Dice.roll rejects more than 10 dice with an input error
# (ArgumentError or a subclass) whose message names the cap of 10, before any
# allocation or draw; 1 to 10 dice behave exactly as before.
#
# The name and location of the cap constant are the developer's choice (see the
# ticket), so these specs only rely on the public behaviour of Rules::Dice.roll.
RSpec.describe "Dice engine cap of 10 dice per roll" do
  supported_sides = [ 4, 6, 8, 10, 12, 20 ]
  cap_message = /\b10\b/

  describe "criterion 1: given a request for 11 d6, when Rules::Dice.roll is called, then an " \
           "explicit input error (class and message naming the cap of 10) is raised and the " \
           "injected random source is never called" do
    it "rejects 11 d6 with an input error naming the cap of 10" do
      expect { Rules::Dice.roll(count: 11, sides: 6, rng: ScriptedRng.new) }
        .to raise_error(ArgumentError, cap_message)
    end

    it "never calls the injected random source for 11 d6" do
      rng = ScriptedRng.new(*Array.new(11, 1))

      expect { Rules::Dice.roll(count: 11, sides: 6, rng: rng) }.to raise_error(ArgumentError)
      expect(rng.draws).to eq(0)
    end

    supported_sides.each do |sides|
      it "rejects 11 d#{sides} as well, without any draw" do
        rng = ScriptedRng.new(*Array.new(11, 1))

        expect { Rules::Dice.roll(count: 11, sides: sides, modifier: 2, rng: rng) }
          .to raise_error(ArgumentError, cap_message)
        expect(rng.draws).to eq(0)
      end
    end

    [ 12, 20, 100, 1_000 ].each do |count|
      it "rejects #{count} dice without any draw" do
        rng = ScriptedRng.new

        expect { Rules::Dice.roll(count: count, sides: 6, rng: rng) }.to raise_error(ArgumentError, cap_message)
        expect(rng.draws).to eq(0)
      end
    end
  end

  describe "criterion 2: given a request for 10,000,000 dice, when Rules::Dice.roll is called, " \
           "then the input error is raised immediately (in less than 100 ms) and no result " \
           "array is allocated" do
    [ 10_000_000, 10**30 ].each do |count|
      it "rejects #{count} dice in less than 100 ms" do
        rng = Random.new(84)
        error = nil

        started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
        begin
          Rules::Dice.roll(count: count, sides: 6, rng: rng)
        rescue ArgumentError => e
          error = e
        end
        elapsed = Process.clock_gettime(Process::CLOCK_MONOTONIC) - started

        expect(error).to be_a(ArgumentError)
        expect(error.message).to match(cap_message)
        expect(elapsed).to be < 0.1
      end

      it "allocates no result array and draws no die for #{count} dice" do
        rng = ScriptedRng.new
        allow(Array).to receive(:new).and_call_original

        expect { Rules::Dice.roll(count: count, sides: 6, rng: rng) }.to raise_error(ArgumentError, cap_message)
        expect(Array).not_to have_received(:new).with(count)
        expect(rng.draws).to eq(0)
      end
    end
  end

  describe "criterion 3: given a request for 10 d6, then for 1 d20, with a fixed seed, when " \
           "Rules::Dice.roll is called, then it succeeds with 10 and 1 results respectively, each " \
           "within the die range, identical to those obtained before the change for the same seed" do
    # Reference values recorded with Rules::Dice at 906d8e2 (before the cap).
    it "rolls 10 d6 with seed 84 exactly as before the cap" do
      result = Rules::Dice.roll(count: 10, sides: 6, rng: Random.new(84))

      expect(result.dice).to eq([ 3, 2, 2, 1, 6, 5, 6, 1, 2, 3 ])
      expect(result.dice).to all(be_between(1, 6))
      expect(result.total).to eq(31)
    end

    it "rolls 1 d20 with seed 84 exactly as before the cap" do
      result = Rules::Dice.roll(count: 1, sides: 20, rng: Random.new(84))

      expect(result.dice).to eq([ 11 ])
      expect(result.total).to eq(11)
    end

    it "rolls 10 d20 + 3 with seed 2026 exactly as before the cap" do
      result = Rules::Dice.roll(count: 10, sides: 20, modifier: 3, rng: Random.new(2026))

      expect(result.dice).to eq([ 2, 7, 14, 14, 20, 6, 13, 3, 14, 1 ])
      expect(result.total).to eq(97)
    end

    (1..10).each do |count|
      supported_sides.each do |sides|
        it "accepts #{count} d#{sides}, drawing exactly #{count} dice within 1..#{sides}" do
          rng = ScriptedRng.new(*Array.new(count, sides))
          result = Rules::Dice.roll(count: count, sides: sides, rng: rng)

          expect(result.dice.size).to eq(count)
          expect(result.dice).to all(be_between(1, sides))
          expect(rng.draws).to eq(count)
        end
      end
    end

    [ 0, -1 ].each do |count|
      it "still rejects #{count} dice (lower bound unchanged)" do
        expect { Rules::Dice.roll(count: count, sides: 6, rng: ScriptedRng.new) }.to raise_error(ArgumentError)
      end
    end
  end
end

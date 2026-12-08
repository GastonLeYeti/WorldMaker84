require "rails_helper"

# Acceptance specs for the initiative roll (Trello RF81yAyf: "Jet d'initiative :
# d20 + modificateur de Dextérité par participant, ordre décroissant, égalités
# départagées par la plus haute Dextérité puis signalées au MJ").
#
# Rules decided by the client (09/10 and 10/10/2026):
#   initiative = d20 + Dexterity modifier;
#   equal totals -> the highest Dexterity score goes first (no d20 re-roll);
#   equal totals AND equal Dexterity scores -> the participants are flagged as
#   tied, to be ordered by the game master (the service picks no order).
#
# Contract expected from the implementation (pure Ruby, no database, app/domain/,
# built on the dice engine Rules::Dice / Rules::Check of PR #69):
#
#   Rules::Initiative.roll(participants:, rng:)
#     participants: Array of Hashes { id:, dexterity:, dexterity_modifier: }
#                   (any participant type: character, creature, NPC)
#     rng:          the Rng port (Random.new(seed) or ScriptedRng in tests)
#     -> Array of entries ordered from first to last to act, each answering
#          #id         the participant id
#          #d20        the d20 rolled for this participant
#          #modifier   the Dexterity modifier applied
#          #total      d20 + modifier
#          #tied_with  ids of the other participants tied with it (same total
#                      and same Dexterity score), to be ordered by the game
#                      master; [] when the participant has a definite place
#
#   Exactly one d20 is drawn per participant, in the order of the input list
#   (so ScriptedRng faces map to participants in input order), and never more.
RSpec.describe "Initiative roll" do
  # Builds a participant as the caller hands it to the service.
  def participant(id, dexterity:, modifier:)
    { id: id, dexterity: dexterity, dexterity_modifier: modifier }
  end

  # Rolls the initiative of the given participants with the given random source.
  def roll(participants, rng)
    Rules::Initiative.roll(participants: participants, rng: rng)
  end

  # Finds the entry of one participant in the ordered result.
  def entry_for(result, id)
    result.find { |entry| entry.id == id } || raise("no initiative entry for #{id.inspect}")
  end

  describe "criterion 1: given two participants with the same total and the same Dexterity score " \
           "(14 each, identical simulated d20) and a third with a higher total, when initiative is " \
           "rolled, then the third is first, the other two are flagged as tied to be ordered by the " \
           "game master, and no d20 is re-rolled" do
    let(:participants) do
      [
        participant("ana", dexterity: 14, modifier: 2),
        participant("bo", dexterity: 14, modifier: 2),
        participant("cy", dexterity: 10, modifier: 0)
      ]
    end
    let(:rng) { ScriptedRng.new(9, 9, 18) }
    let(:result) { roll(participants, rng) }

    it "puts the participant with the higher total first, with a definite place" do
      expect(result.first.id).to eq("cy")
      expect(result.first.total).to eq(18)
      expect(result.first.tied_with).to eq([])
    end

    it "flags the two participants of equal total and equal Dexterity as tied with each other" do
      expect(entry_for(result, "ana").tied_with).to eq([ "bo" ])
      expect(entry_for(result, "bo").tied_with).to eq([ "ana" ])
    end

    it "keeps the two tied participants right after the first one, both at a total of 11" do
      expect(result.drop(1).map(&:id)).to contain_exactly("ana", "bo")
      expect(result.drop(1).map(&:total)).to eq([ 11, 11 ])
    end

    it "draws exactly one d20 per participant and keeps the drawn values (no re-roll)" do
      result
      expect(rng.draws).to eq(3)
      expect(entry_for(result, "ana").d20).to eq(9)
      expect(entry_for(result, "bo").d20).to eq(9)
    end

    it "flags all three as tied when three participants share the same total and Dexterity" do
      trio = [
        participant("x", dexterity: 12, modifier: 1),
        participant("y", dexterity: 12, modifier: 1),
        participant("z", dexterity: 12, modifier: 1)
      ]
      result = roll(trio, ScriptedRng.new(5, 5, 5))

      expect(entry_for(result, "x").tied_with).to contain_exactly("y", "z")
      expect(entry_for(result, "y").tied_with).to contain_exactly("x", "z")
      expect(entry_for(result, "z").tied_with).to contain_exactly("x", "y")
    end

    it "keeps two separate tie groups apart (a participant is never tied with another total)" do
      four = [
        participant("a1", dexterity: 14, modifier: 2),
        participant("a2", dexterity: 14, modifier: 2),
        participant("b1", dexterity: 10, modifier: 0),
        participant("b2", dexterity: 10, modifier: 0)
      ]
      result = roll(four, ScriptedRng.new(15, 15, 4, 4))

      expect(result.map(&:total)).to eq([ 17, 17, 4, 4 ])
      expect(result.first(2).map(&:id)).to contain_exactly("a1", "a2")
      expect(entry_for(result, "a1").tied_with).to eq([ "a2" ])
      expect(entry_for(result, "b1").tied_with).to eq([ "b2" ])
    end
  end

  describe "criterion 2: given two participants with the same total, A (Dexterity 12, modifier +1, " \
           "simulated d20 12 -> 13) and B (Dexterity 16, modifier +3, simulated d20 10 -> 13), when " \
           "initiative is rolled, then B goes before A, neither is flagged as tied and no d20 is " \
           "re-rolled (the d20 give back 12 and 10)" do
    let(:participants) do
      [
        participant("A", dexterity: 12, modifier: 1),
        participant("B", dexterity: 16, modifier: 3)
      ]
    end
    let(:rng) { ScriptedRng.new(12, 10) }
    let(:result) { roll(participants, rng) }

    it "puts B (highest Dexterity score) before A" do
      expect(result.map(&:id)).to eq([ "B", "A" ])
    end

    it "gives both the same total of 13" do
      expect(result.map(&:total)).to eq([ 13, 13 ])
    end

    it "flags neither participant as tied" do
      expect(result.map(&:tied_with)).to eq([ [], [] ])
    end

    it "keeps the drawn d20 (12 for A, 10 for B) and draws no extra die" do
      result
      expect(rng.draws).to eq(2)
      expect(entry_for(result, "A").d20).to eq(12)
      expect(entry_for(result, "B").d20).to eq(10)
    end

    it "breaks the tie on the Dexterity score, whatever the input order" do
      reversed = roll(participants.reverse, ScriptedRng.new(10, 12))

      expect(reversed.map(&:id)).to eq([ "B", "A" ])
    end

    it "breaks the tie on the Dexterity score, not on the modifier" do
      same_modifier = [
        participant("low", dexterity: 14, modifier: 2),
        participant("high", dexterity: 15, modifier: 2)
      ]
      result = roll(same_modifier, ScriptedRng.new(8, 8))

      expect(result.map(&:id)).to eq([ "high", "low" ])
      expect(result.map(&:tied_with)).to eq([ [], [] ])
    end

    it "never lets a higher Dexterity score overtake a higher total" do
      uneven = [
        participant("nimble", dexterity: 18, modifier: 4),
        participant("clumsy", dexterity: 8, modifier: -1)
      ]
      result = roll(uneven, ScriptedRng.new(3, 15))

      expect(result.map(&:id)).to eq([ "clumsy", "nimble" ])
      expect(result.map(&:total)).to eq([ 14, 7 ])
    end
  end

  describe "criterion 3: given three participants with Dexterity modifiers +2, 0 and -1 and a seeded " \
           "random source, when initiative is rolled, then each participant has a d20 between 1 and " \
           "20, its modifier and a total equal to d20 + modifier, and the list is sorted by " \
           "decreasing total" do
    let(:participants) do
      [
        participant("rogue", dexterity: 15, modifier: 2),
        participant("cleric", dexterity: 10, modifier: 0),
        participant("ogre", dexterity: 8, modifier: -1)
      ]
    end
    let(:result) { roll(participants, Random.new(84)) }

    it "returns one entry per participant" do
      expect(result.map(&:id)).to contain_exactly("rogue", "cleric", "ogre")
    end

    it "rolls an integer d20 between 1 and 20 for each participant" do
      expect(result.map(&:d20)).to all(be_an(Integer).and(be_between(1, 20)))
    end

    it "exposes each participant's Dexterity modifier, the negative one included" do
      expect(entry_for(result, "rogue").modifier).to eq(2)
      expect(entry_for(result, "cleric").modifier).to eq(0)
      expect(entry_for(result, "ogre").modifier).to eq(-1)
    end

    it "totals each d20 plus its modifier" do
      result.each { |entry| expect(entry.total).to eq(entry.d20 + entry.modifier) }
    end

    it "sorts the list by decreasing total" do
      totals = result.map(&:total)
      expect(totals).to eq(totals.sort.reverse)
    end

    it "sorts by decreasing total for many seeds" do
      (1..50).each do |seed|
        totals = roll(participants, Random.new(seed)).map(&:total)
        expect(totals).to eq(totals.sort.reverse), "seed #{seed} gave #{totals.inspect}"
      end
    end

    it "uses the injected random source: scripted d20 7, 19, 2 give totals 9, 19, 1" do
      result = roll(participants, ScriptedRng.new(7, 19, 2))

      expect(result.map(&:id)).to eq(%w[cleric rogue ogre])
      expect(result.map(&:total)).to eq([ 19, 9, 1 ])
    end
  end

  describe "criterion 4: given the same list of participants and the same seed, when initiative is " \
           "rolled twice, then both results are identical (d20, totals and order)" do
    let(:participants) do
      [
        participant("rogue", dexterity: 15, modifier: 2),
        participant("cleric", dexterity: 10, modifier: 0),
        participant("ogre", dexterity: 8, modifier: -1),
        participant("wolf", dexterity: 15, modifier: 2),
        participant("bandit", dexterity: 12, modifier: 1)
      ]
    end

    # Reduces a result to the values that must be reproducible.
    def snapshot(result)
      result.map { |entry| [ entry.id, entry.d20, entry.modifier, entry.total, entry.tied_with.sort ] }
    end

    it "gives identical d20, totals, order and tie flags for the same seed" do
      first = roll(participants, Random.new(2084))
      second = roll(participants, Random.new(2084))

      expect(snapshot(second)).to eq(snapshot(first))
    end
  end

  describe "criterion 5: given an empty list of participants, when initiative is rolled, then the " \
           "result is an empty list, without error" do
    it "returns an empty list" do
      expect(roll([], Random.new(1))).to eq([])
    end

    it "draws no die" do
      rng = ScriptedRng.new
      roll([], rng)

      expect(rng.draws).to eq(0)
    end
  end

  describe "criterion 6: given a simulated source giving 20 to a participant with modifier -1 and 1 " \
           "to a participant with modifier +5, when initiative is rolled, then the totals are 19 and 6 " \
           "and the first goes before the second (the d20 is never replaced by the Dexterity alone)" do
    let(:participants) do
      [
        participant("lucky", dexterity: 8, modifier: -1),
        participant("agile", dexterity: 20, modifier: 5)
      ]
    end
    let(:result) { roll(participants, ScriptedRng.new(20, 1)) }

    it "totals 19 for the natural 20 with -1 and 6 for the natural 1 with +5" do
      expect(entry_for(result, "lucky").total).to eq(19)
      expect(entry_for(result, "agile").total).to eq(6)
    end

    it "puts the participant with the higher total first despite its lower Dexterity" do
      expect(result.map(&:id)).to eq(%w[lucky agile])
    end

    it "keeps the rolled d20 on each entry" do
      expect(entry_for(result, "lucky").d20).to eq(20)
      expect(entry_for(result, "agile").d20).to eq(1)
    end
  end
end

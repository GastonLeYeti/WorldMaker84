require "rails_helper"

# Acceptance specs for Trello Ll4LUP4e (max hit points of a sheet, option B),
# criteria 3, 4 and 5 (criterion 1 lives in
# spec/requests/character_creation/forged_hit_points_spec.rb).
#
# Rule: max HP = maximum of the job's hit die + 2 x Constitution modifier,
# the modifier being (final Constitution - 10) / 2 rounded down, final
# Constitution = 10 + race modifier + job modifier + spread points.
#
# Contract: `Character#max_hit_points` returns that Integer, computed on read
# from the race, the job and the points (it may delegate to Rules::CharacterSheet
# or a neighbouring service); no max hit point column on `characters`, no writer.
RSpec.describe "Max hit points of a character sheet", type: :model do
  let(:party) { create(:party) }

  # A saved sheet whose final Constitution is 10 + race_con + job_con + con_points;
  # the remaining points go to Strength so the 6 points are always spread.
  def sheet(hit_die:, race_con: 0, job_con: 0, con_points: 0, job_name: "Job")
    race = create(:race, universe: party.universe, constitution_modifier: race_con, strength_modifier: 0)
    job = create(:job, universe: party.universe, name: job_name, hit_die: hit_die,
                       constitution_modifier: job_con, strength_modifier: 0)
    create(:character, party: party, race: race, job: job,
                       strength_points: 6 - con_points, dexterity_points: 0, constitution_points: con_points)
  end

  def final_constitution(character)
    10 + character.race.constitution_modifier + character.job.constitution_modifier + character.constitution_points
  end

  describe "criterion 3: Rôdeur (d8) de Constitution finale 12 → 10 PV ; Barbare (d12) de Constitution finale 16 → 18 PV" do
    it "gives 10 max hit points to a Rôdeur d8 with a final Constitution of 12" do
      ranger = sheet(hit_die: "d8", job_name: "Rôdeur", con_points: 2)

      expect(final_constitution(ranger)).to eq(12)
      expect(ranger.max_hit_points).to eq(10)
    end

    it "gives 18 max hit points to a Barbare d12 with a final Constitution of 16" do
      barbarian = sheet(hit_die: "d12", job_name: "Barbare", race_con: 2, job_con: 2, con_points: 2)

      expect(final_constitution(barbarian)).to eq(16)
      expect(barbarian.max_hit_points).to eq(18)
    end

    it "uses the maximum of each allowed hit die (Constitution 10: d6 → 6, d8 → 8, d10 → 10, d12 → 12)" do
      results = %w[d6 d8 d10 d12].map { |die| sheet(hit_die: die).max_hit_points }

      expect(results).to eq([ 6, 8, 10, 12 ])
    end
  end

  describe "criterion 4: d6 et Constitution finale 9 → 4 PV, Constitution finale 7 → 2 PV (modificateur arrondi vers le bas)" do
    it "gives 4 max hit points (6 + 2 x -1) to a d6 sheet with a final Constitution of 9" do
      character = sheet(hit_die: "d6", race_con: -1)

      expect(final_constitution(character)).to eq(9)
      expect(character.max_hit_points).to eq(4)
    end

    it "gives 2 max hit points (6 + 2 x -2) to a d6 sheet with a final Constitution of 7" do
      character = sheet(hit_die: "d6", race_con: -2, job_con: -1)

      expect(final_constitution(character)).to eq(7)
      expect(character.max_hit_points).to eq(2)
    end

    it "rounds an odd Constitution above 10 down too (d6, Constitution 11 → 6 + 2 x 0 = 6)" do
      character = sheet(hit_die: "d6", con_points: 1)

      expect(character.max_hit_points).to eq(6)
    end

    it "returns an Integer" do
      expect(sheet(hit_die: "d6", race_con: -1).max_hit_points).to be_an(Integer)
    end
  end

  describe "criterion 5: la Constitution passe de 10 à 12 → les PV passent de « max du dé + 0 » à « max du dé + 2 », sans PV stockés" do
    it "recomputes the max hit points of a saved sheet from 8 to 10 when 2 points move to Constitution" do
      character = sheet(hit_die: "d8", con_points: 0)
      expect(Character.find(character.id).max_hit_points).to eq(8)

      character.update!(strength_points: 4, constitution_points: 2)

      expect(Character.find(character.id).max_hit_points).to eq(10)
    end

    it "follows a change of the job's hit die without touching the sheet" do
      character = sheet(hit_die: "d8")

      character.job.update!(hit_die: "d12")

      expect(Character.find(character.id).max_hit_points).to eq(12)
    end

    # The current hit points of the combat (current_hit_points) are a state of
    # the sheet, not the maximum: only that column is allowed.
    it "stores no max hit point value on the characters table" do
      expect(Character.column_names.grep(/hit|hp|life|vie/i) - %w[current_hit_points]).to be_empty
    end

    it "offers no writer for the max hit points" do
      expect(Character.new).not_to respond_to(:max_hit_points=)
    end
  end
end

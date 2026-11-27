require "rails_helper"

# Acceptance (Trello UysqIGNg "Modèle Armory"), criteria 2 to 5. Contract:
# spec/factories/armories.rb.
RSpec.describe "Armory", type: :model do
  let(:described_class) { "Armory".constantize }
  let(:universe) { create(:universe) }
  let(:other_universe) { create(:universe) }
  let(:orc) { create(:race, universe: universe, name: "Orc") }
  let(:human) { create(:race, universe: universe, name: "Humain") }
  let(:elf) { create(:race, universe: universe, name: "Elfe") }
  let(:warrior) { create(:job, universe: universe, name: "Guerrier") }
  let(:wizard) { create(:job, universe: universe, name: "Magicien") }
  let(:thief) { create(:job, universe: universe, name: "Voleur") }

  def equippable?(armory, race, job) = armory.equippable_by?(race: race, job: job)

  describe "criterion 2: given an invalid restriction or range type, when it is saved, then it is refused" do
    it "refuses allowed races that include a race of another universe" do
      foreign = create(:race, universe: other_universe)
      armory = build(:armory, universe: universe, all_races: false, allowed_races: [ orc, foreign ])

      expect { expect(armory.save).to be(false) }.not_to change(described_class, :count)
      expect(armory.errors[:allowed_races]).to be_present
    end

    it "refuses allowed jobs that include a job of another universe" do
      foreign = create(:job, universe: other_universe)
      armory = build(:armory, universe: universe, all_jobs: false, allowed_jobs: [ foreign ])

      expect { expect(armory.save).to be(false) }.not_to change(described_class, :count)
      expect(armory.errors[:allowed_jobs]).to be_present
    end

    it "refuses a missing range type" do
      armory = build(:armory, universe: universe, range_type: nil)

      expect(armory).not_to be_valid
      expect(armory.errors[:range_type]).to be_present
    end

    it "refuses a range type other than targeted and area, with a validation error and no exception" do
      armory = build(:armory, universe: universe, range_type: "melee")

      expect(armory).not_to be_valid
      expect(armory.errors[:range_type]).to be_present
    end

    it "accepts the two range types" do
      expect(build(:armory, universe: universe, range_type: "targeted")).to be_valid
      expect(build(:armory, universe: universe, range_type: "area")).to be_valid
    end

    it "refuses an armory without a name or without a universe" do
      expect(build(:armory, universe: universe, name: "")).not_to be_valid
      expect(build(:armory, universe: nil)).not_to be_valid
    end

    it "refuses an armory without a universe at the database level too" do
      armory = create(:armory, universe: universe)

      expect { armory.update_columns(universe_id: nil) }.to raise_error(ActiveRecord::NotNullViolation)
    end

    it "keeps no trace of a refused armory and its restriction rows" do
      foreign = create(:race, universe: other_universe)
      armory = build(:armory, universe: universe, all_races: false, allowed_races: [ foreign ])
      armory.save

      expect(described_class.where(universe: universe)).to be_empty
    end
  end

  describe "criterion 3: given an item reserved to a list of jobs and open to all races" do
    let(:armory) { create(:armory, universe: universe, all_races: true, all_jobs: false, allowed_jobs: [ warrior ]) }

    it "refuses a character of another job, whatever his race" do
      [ orc, human, elf ].each { |race| expect(equippable?(armory, race, wizard)).to be(false) }
      expect(equippable?(armory, human, thief)).to be(false)
    end

    it "lets a character of a listed job equip it, whatever his race" do
      [ orc, human, elf ].each { |race| expect(equippable?(armory, race, warrior)).to be(true) }
    end
  end

  describe "criterion 4: given an item reserved to Orcs or to warrior jobs (race list and job list)" do
    let(:armory) do
      create(:armory, universe: universe, all_races: false, allowed_races: [ orc ],
                      all_jobs: false, allowed_jobs: [ warrior ])
    end

    it "lets an Orc wizard equip it (race of the list)" do
      expect(equippable?(armory, orc, wizard)).to be(true)
    end

    it "lets a human warrior equip it (job of the list)" do
      expect(equippable?(armory, human, warrior)).to be(true)
    end

    it "lets an Orc warrior equip it" do
      expect(equippable?(armory, orc, warrior)).to be(true)
    end

    it "refuses a human wizard (neither the race nor the job is listed)" do
      expect(equippable?(armory, human, wizard)).to be(false)
    end
  end

  describe "criterion 5: given a race list with all jobs, then an item open to all races and all jobs" do
    let(:orc_only) { create(:armory, universe: universe, all_races: false, allowed_races: [ orc ], all_jobs: true) }
    let(:open_item) { create(:armory, universe: universe, all_races: true, all_jobs: true) }

    it "refuses a character outside the race list, whatever his job" do
      [ warrior, wizard, thief ].each { |job| expect(equippable?(orc_only, human, job)).to be(false) }
    end

    it "lets a character of a listed race equip it, whatever his job" do
      [ warrior, wizard, thief ].each { |job| expect(equippable?(orc_only, orc, job)).to be(true) }
    end

    it "lets every character equip the item open to all races and all jobs" do
      [ orc, human, elf ].product([ warrior, wizard, thief ]).each do |race, job|
        expect(equippable?(open_item, race, job)).to be(true)
      end
    end

    it "defaults to all races and all jobs when no restriction is given" do
      armory = described_class.new

      expect([ armory.all_races, armory.all_jobs ]).to eq([ true, true ])
    end
  end
end

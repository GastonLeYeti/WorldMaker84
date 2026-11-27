require "rails_helper"

# Acceptance specs for Trello 4Fnj93rC (server-side computation of the
# characteristics of a sheet), criteria 3, 4 and 5 (the pure domain part).
#
# Contract fixed by the acceptance specs (the ticket leaves the names free):
# - `Rules::CharacterSheet.call(race:, job:, points: {}, bonus_skill: nil)`
#   in app/domain/rules/character_sheet.rb, pure (no database access): `race`
#   and `job` respond to the six `<characteristic>_modifier` readers and to
#   `own_skill`; `points` is a Hash keyed by characteristic symbol (missing
#   key = 0); `bonus_skill` is a Skill (responds to `name`) or nil.
# - the six characteristics, in sheet order: :strength, :dexterity,
#   :constitution, :intelligence, :wisdom, :charisma (Rules::CharacterSheet::CHARACTERISTICS).
# - the result responds to `characteristics` (Hash keyed by those symbols, each
#   value a Hash with :base, :race, :job, :points, :total, :modifier) and to
#   `skills` (Array of Hash { name:, origin: } with origin :racial, :job or
#   :bonus, in that order; no bonus entry when `bonus_skill` is nil).
# - `Rules::CharacterSheet.modifier(score)` is (score - 10) / 2 rounded down.
RSpec.describe "Rules::CharacterSheet" do
  # Resolved lazily: an absent service fails the examples, not the load.
  let(:sheet_class) { Rules::CharacterSheet }
  let(:keys) { %i[strength dexterity constitution intelligence wisdom charisma] }
  let(:race) { build(:race) }
  let(:job) { build(:job) }

  describe "criterion 3: a race and a job without modifier and no point spread" do
    it "gives 10 and a modifier of 0 to each of the 6 characteristics" do
      sheet = sheet_class.call(race: race, job: job)

      expect(sheet.characteristics.keys).to eq(keys)
      expect(sheet.characteristics.values.map { |c| c.values_at(:total, :modifier) }).to all(eq([ 10, 0 ]))
    end

    it "decomposes each characteristic as Base 10 · Race 0 · Job 0 · Points 0" do
      sheet = sheet_class.call(race: race, job: job)

      expect(sheet.characteristics.values)
        .to all(include(base: 10, race: 0, job: 0, points: 0))
    end
  end

  describe "criterion 4: race Dexterity +3, job Charisma -1, 2 points spread on Dexterity" do
    let(:race) { build(:race, dexterity_modifier: 3) }
    let(:job) { build(:job, charisma_modifier: -1) }
    let(:sheet) { sheet_class.call(race: race, job: job, points: { dexterity: 2 }) }

    it "gives Dexterity 15 (modifier 2) with its decomposition 10 · 3 · 0 · 2" do
      expect(sheet.characteristics[:dexterity]).to eq(base: 10, race: 3, job: 0, points: 2, total: 15, modifier: 2)
    end

    it "gives Charisma 9 (modifier -1) with its decomposition 10 · 0 · -1 · 0" do
      expect(sheet.characteristics[:charisma]).to eq(base: 10, race: 0, job: -1, points: 0, total: 9, modifier: -1)
    end

    it "leaves the four other characteristics at 10 (modifier 0)" do
      others = sheet.characteristics.slice(:strength, :constitution, :intelligence, :wisdom)

      expect(others.values.map { |c| c.values_at(:total, :modifier) }).to all(eq([ 10, 0 ]))
    end

    it "adds a race modifier and a job modifier of the same characteristic" do
      both = sheet_class.call(race: build(:race, strength_modifier: 2), job: build(:job, strength_modifier: -3))

      expect(both.characteristics[:strength]).to include(race: 2, job: -3, total: 9, modifier: -1)
    end

    it "sets no ceiling on a characteristic" do
      huge = sheet_class.call(race: build(:race, wisdom_modifier: 40), job: build(:job, wisdom_modifier: 40),
                                  points: { wisdom: 6 })

      expect(huge.characteristics[:wisdom]).to include(total: 96, modifier: 43)
    end
  end

  describe "criterion 5: modifier = (score - 10) / 2 rounded down" do
    it "gives -1, -1, 0, 0 and 1 for scores 8, 9, 10, 11 and 12" do
      expect([ 8, 9, 10, 11, 12 ].map { |score| sheet_class.modifier(score) }).to eq([ -1, -1, 0, 0, 1 ])
    end

    it "rounds down below zero as well (7 -> -2, 6 -> -2, 1 -> -5) and up the scale (13 -> 1, 15 -> 2)" do
      expect([ 7, 6, 1, 13, 15 ].map { |score| sheet_class.modifier(score) }).to eq([ -2, -2, -5, 1, 2 ])
    end

    it "applies the same rounding to the modifier of a computed characteristic" do
      sheet = sheet_class.call(race: build(:race, strength_modifier: -2), job: build(:job, strength_modifier: 1))

      expect(sheet.characteristics[:strength]).to include(total: 9, modifier: -1)
    end
  end

  describe "criterion 5: the three skills with their origin" do
    let(:race) { build(:race, own_skill: "Night vision") }
    let(:job) { build(:job, own_skill: "Tracking") }

    it "lists the racial, the job and the bonus skill, in that order, with their origin" do
      sheet = sheet_class.call(race: race, job: job, bonus_skill: build(:skill, name: "Climbing"))

      expect(sheet.skills).to eq([ { name: "Night vision", origin: :racial },
                                   { name: "Tracking", origin: :job },
                                   { name: "Climbing", origin: :bonus } ])
    end

    it "lists no bonus skill when none is given" do
      expect(sheet_class.call(race: race, job: job).skills.map { |s| s[:origin] }).to eq(%i[racial job])
    end
  end

  describe "pure domain service: nothing is written and nothing is read from the database" do
    it "runs no SQL statement on unsaved records" do
      statements = []
      subscriber = ActiveSupport::Notifications.subscribe("sql.active_record") do |*, payload|
        statements << payload[:sql] unless payload[:name] == "SCHEMA"
      end
      built_race = build(:race, dexterity_modifier: 1)
      built_job = build(:job)
      statements.clear

      sheet_class.call(race: built_race, job: built_job, points: { dexterity: 2 })

      ActiveSupport::Notifications.unsubscribe(subscriber)
      expect(statements).to eq([])
    end
  end
end

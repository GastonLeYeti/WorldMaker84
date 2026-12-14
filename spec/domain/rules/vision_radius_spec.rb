require "rails_helper"

# Acceptance (Trello rPtrXWAF "Rayon de vision d'un personnage : base 4 cases,
# +2 une seule fois avec une compétence « Vision », + bonus d'objet fourni,
# jamais sous 1 case").
#
# Contract asked of the developer (the ticket leaves the names free, the specs
# need fixed ones):
# - `Rules::VisionRadius.call(character:, item_bonus: 0)` in
#   `app/domain/rules/vision_radius.rb`; `item_bonus` is the signed total of
#   the vision bonuses of the equipped items, given by the caller (0 when
#   omitted);
# - it returns an object answering `radius`, `base`, `skill_bonus` and
#   `item_bonus` (a `Data.define`, like Rules::CharacterSheet::Result);
# - radius = max(1, base 4 + skill bonus (0 or 2) + item bonus);
# - "has a Vision skill" = the bonus skill of the sheet is the "Vision" entry
#   of the pool, or the free-text own skill of its race or of its job is
#   "Vision"; the bonus is +2 at most. The comparison rule for free text (case,
#   surrounding spaces) is the developer's choice: only the exact spelling
#   "Vision" is required to count, so no other spelling is tested here;
# - the pool entry is recognised without relying on its database id;
# - no characteristic changes the radius;
# - no route or permitted controller parameter lets a request set the radius.
RSpec.describe "Rules::VisionRadius" do
  # Pool skill with the given name, reused when it already exists (the unique
  # index on lower(name) forbids a second one).
  def pool_skill(name)
    Skill.where("lower(name) = lower(?)", name).first || Skill.create!(name: name)
  end

  def radius_of(character, **options)
    Rules::VisionRadius.call(character: character, **options)
  end

  # Character whose own skills (race, job) and bonus skill are given; the race
  # and the job belong to the universe of the party.
  def sheet(bonus: "Perception", race_skill: "Sees in the dark.", job_skill: "Skins the animals it hunts.", **attrs)
    party = create(:party)
    race = create(:race, universe: party.universe, own_skill: race_skill, **attrs.fetch(:race, {}))
    job = create(:job, universe: party.universe, own_skill: job_skill, **attrs.fetch(:job, {}))
    create(:character, party: party, race: race, job: job, bonus_skill: pool_skill(bonus), **attrs.fetch(:points, {}))
  end

  describe "criterion 1: given a sheet without the Vision skill and an item bonus total of -10, then -3, " \
           "then +1, when its vision radius is computed, then it is 1 (never under one cell, never 0 nor " \
           "negative), 1 and 5" do
    let(:character) { sheet }

    it "is 1 with an item bonus of -10, never 0 nor negative" do
      expect(radius_of(character, item_bonus: -10).radius).to eq(1)
    end

    it "is 1 with an item bonus of -3" do
      expect(radius_of(character, item_bonus: -3).radius).to eq(1)
    end

    it "is 5 with an item bonus of +1, the item bonus being reported as given" do
      result = radius_of(character, item_bonus: 1)

      expect(result.radius).to eq(5)
      expect(result.item_bonus).to eq(1)
    end
  end

  describe "criterion 2: given a sheet whose bonus skill is Perception (not Vision), when its vision radius " \
           "is computed, then it is 4, with a skill bonus of 0 and an item bonus of 0" do
    it "is 4 = base 4 + skill bonus 0 + item bonus 0 (item bonus omitted)" do
      result = radius_of(sheet(bonus: "Perception"))

      expect([ result.radius, result.base, result.skill_bonus, result.item_bonus ]).to eq([ 4, 4, 0, 0 ])
    end
  end

  describe "criterion 3: given two sheets without the Vision skill, one with final Wisdom and Dexterity 8, " \
           "the other with final Wisdom and Dexterity 18, when their vision radius is computed, then both " \
           "are 4: no characteristic changes the radius" do
    let(:low) do
      sheet(race: { wisdom_modifier: -2, dexterity_modifier: -2 },
            points: { strength_points: 2, dexterity_points: 0, constitution_points: 2, intelligence_points: 2,
                      wisdom_points: 0, charisma_points: 0 })
    end
    let(:high) do
      sheet(race: { wisdom_modifier: 4, dexterity_modifier: 4 },
            job: { wisdom_modifier: 4, dexterity_modifier: 2 },
            points: { strength_points: 2, dexterity_points: 2, constitution_points: 2, intelligence_points: 0,
                      wisdom_points: 0, charisma_points: 0 })
    end

    def finals(character)
      points = { dexterity: character.dexterity_points, wisdom: character.wisdom_points }
      Rules::CharacterSheet.call(race: character.race, job: character.job, points: points)
                           .characteristics.slice(:wisdom, :dexterity).transform_values { |value| value[:total] }
    end

    it "builds the two sheets with final Wisdom and Dexterity 8 and 18" do
      expect(finals(low)).to eq(wisdom: 8, dexterity: 8)
      expect(finals(high)).to eq(wisdom: 18, dexterity: 18)
    end

    it "gives 4 to both sheets" do
      expect([ radius_of(low).radius, radius_of(high).radius ]).to eq([ 4, 4 ])
    end
  end

  describe "criterion 4: given a sheet whose race has Vision as own skill and whose bonus skill is Vision too, " \
           "when its vision radius is computed, then it is 6 and not 8: the skill bonus is 2 only once" do
    # The sheet validation refuses a bonus skill already acquired, so the race
    # skill is renamed after the sheet exists (the game master may edit it).
    it "is 6 with a skill bonus of 2" do
      character = sheet(bonus: "Vision")
      character.race.update!(own_skill: "Vision")

      result = radius_of(character.reload)

      expect(result.radius).to eq(6)
      expect(result.skill_bonus).to eq(2)
    end

    it "is 6 when the race and the job both have Vision as own skill" do
      result = radius_of(sheet(race_skill: "Vision", job_skill: "Vision"))

      expect([ result.radius, result.skill_bonus ]).to eq([ 6, 2 ])
    end
  end

  describe "criterion 5: given a sheet whose bonus skill is Vision, when its vision radius is computed, then " \
           "it is 6, broken down into base 4, skill bonus 2 and item bonus 0" do
    it "is 6 = 4 + 2 + 0" do
      result = radius_of(sheet(bonus: "Vision"))

      expect([ result.radius, result.base, result.skill_bonus, result.item_bonus ]).to eq([ 6, 4, 2, 0 ])
    end
  end

  describe "criterion 6: given a sheet whose bonus skill is Perception but whose job has Vision as own skill " \
           "(free text), when its vision radius is computed, then it is 6; for a job whose own skill is " \
           "« Vision nocturne améliorée » or Perception, it is 4" do
    it "is 6 with a job own skill Vision" do
      expect(radius_of(sheet(bonus: "Perception", job_skill: "Vision")).radius).to eq(6)
    end

    it "is 4 with a job own skill « Vision nocturne améliorée »" do
      expect(radius_of(sheet(bonus: "Perception", job_skill: "Vision nocturne améliorée")).radius).to eq(4)
    end

    # Perception as bonus skill would be refused (already acquired by the job).
    it "is 4 with a job own skill Perception" do
      expect(radius_of(sheet(bonus: "Survie", job_skill: "Perception")).radius).to eq(4)
    end
  end

  describe "criterion 7: given the pool loaded from seeds/skills.yml, a sheet whose bonus skill is Vision, " \
           "then the pool loading run again (bin/rails db:seed a second time), when its vision radius is " \
           "computed again, then it is still 6" do
    it "is still 6 after the seed runs a second time" do
      Rails.application.load_seed
      character = sheet(bonus: "Vision")
      expect(radius_of(character).radius).to eq(6)

      Rails.application.load_seed

      expect(radius_of(Character.find(character.id)).radius).to eq(6)
    end

    # A pool reloaded from scratch gives Vision another id: nothing computed
    # before (memoised id, constant) may keep pointing at the old one.
    it "recognises a Vision entry recreated under another id" do
      first = sheet(bonus: "Vision")
      expect(radius_of(first).radius).to eq(6)
      old_id = first.bonus_skill_id

      first.token_position&.destroy!
      first.destroy!
      Skill.find(old_id).destroy!
      vision = Skill.create!(id: old_id + 100_000, name: "Vision")
      second = sheet(bonus: "Vision")

      expect(second.bonus_skill_id).to eq(vision.id)
      expect(radius_of(second).radius).to eq(6)
    end
  end

  describe "criterion 8: given the routes of the application, when looking for a vision radius parameter " \
           "accepted from a request (bin/rails routes and permitted parameters), then no route nor permitted " \
           "parameter lets the client set the computed radius" do
    # Names under which a request could carry the computed radius or one of
    # its parts. The vision bonus of an item is an armory attribute the game
    # master may set, not a part of the computed radius: it is not listed.
    forbidden = /\b(vision_radius|radius|skill_bonus|item_bonus)\b/

    it "has no route naming the radius or its parts" do
      paths = Rails.application.routes.routes.map { |route| route.path.spec.to_s }

      expect(paths.grep(forbidden)).to be_empty
    end

    it "has no controller reading or permitting the radius or its parts" do
      offenders = Rails.root.glob("app/controllers/**/*.rb").select { |file| File.read(file).match?(forbidden) }

      expect(offenders).to be_empty
    end
  end
end

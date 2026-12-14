require "rails_helper"

# Acceptance (game master settings of the fog), rule 2: the manual adjustment
# of the vision radius adds to the automatic computation, never replaces it;
# the final radius is max(1, automatic + adjustment). Contract:
# spec/support/fog_gm_controls_helpers.rb.
RSpec.describe "Rules::VisionRadius with the adjustment of the game master", :fog_gm_controls do
  def pool_skill(name)
    Skill.where("lower(name) = lower(?)", name).first || Skill.create!(name: name)
  end

  # A sheet without the Vision skill, or with it as bonus skill.
  def sheet(vision: false)
    party = create(:party)
    race = create(:race, universe: party.universe, own_skill: "Sees in the dark.")
    job = create(:job, universe: party.universe, own_skill: "Skins the animals it hunts.")
    create(:character, party: party, race: race, job: job, bonus_skill: pool_skill(vision ? "Vision" : "Perception"))
  end

  def adjusted(character, adjustment)
    character.update_columns(vision_adjustment: adjustment)
    Character.find(character.id)
  end

  def radius_of(character, **options) = Rules::VisionRadius.call(character: character, **options)

  it "gives a new sheet an adjustment of 0: the radius stays the automatic one (4)" do
    result = radius_of(Character.find(sheet.id))

    expect([ result.radius, result.adjustment ]).to eq([ 4, 0 ])
  end

  it "adds +3 to the automatic radius of a sheet without Vision: 4 + 3 = 7" do
    result = radius_of(adjusted(sheet, 3))

    expect([ result.radius, result.base, result.skill_bonus, result.item_bonus, result.adjustment ]).to eq([ 7, 4, 0, 0, 3 ])
  end

  it "adds the adjustment on top of the skill bonus, without replacing it: 4 + 2 + 3 = 9" do
    result = radius_of(adjusted(sheet(vision: true), 3))

    expect([ result.radius, result.skill_bonus, result.adjustment ]).to eq([ 9, 2, 3 ])
  end

  it "adds the adjustment on top of the item bonus given by the caller: 4 + 1 + 2 = 7" do
    result = radius_of(adjusted(sheet, 2), item_bonus: 1)

    expect([ result.radius, result.item_bonus, result.adjustment ]).to eq([ 7, 1, 2 ])
  end

  it "lowers the radius with a negative adjustment: 4 - 2 = 2" do
    expect(radius_of(adjusted(sheet, -2)).radius).to eq(2)
  end

  it "never goes under one cell: 4 - 3 = 1 and 4 - 10 = 1, never 0 nor negative" do
    expect(radius_of(adjusted(sheet, -3)).radius).to eq(1)
    expect(radius_of(adjusted(sheet, -10)).radius).to eq(1)
  end

  it "keeps the adjustment in the result even when the floor of one cell applies" do
    expect(radius_of(adjusted(sheet, -10)).adjustment).to eq(-10)
  end

  describe "storage of the adjustment" do
    let!(:character) { sheet }

    it "is 0 by default for a new character" do
      expect(Character.find(character.id).vision_adjustment).to eq(0)
    end

    it "refuses NULL in the database" do
      expect do
        Character.transaction(requires_new: true) { character.update_columns(vision_adjustment: nil) }
      end.to raise_error(ActiveRecord::NotNullViolation)
    end

    [ -11, 11, 100 ].each do |value|
      it "refuses #{value} in the database (CHECK between -10 and +10)" do
        expect do
          Character.transaction(requires_new: true) { character.update_columns(vision_adjustment: value) }
        end.to raise_error(ActiveRecord::StatementInvalid)
        expect(Character.find(character.id).vision_adjustment).to eq(0)
      end
    end

    [ -10, 0, 10 ].each do |value|
      it "accepts #{value} in the database" do
        character.update_columns(vision_adjustment: value)

        expect(Character.find(character.id).vision_adjustment).to eq(value)
      end
    end

    it "refuses -11 and 11 in the model validation too" do
      [ -11, 11 ].each do |value|
        character.vision_adjustment = value
        expect(character).not_to be_valid
        expect(character.errors[:vision_adjustment]).not_to be_empty
      end
    end
  end

  describe "storage of the memory of the fog" do
    it "is on by default for a new map" do
      map = create(:map_state)

      expect(MapState.find(map.id).fog_memory).to be(true)
    end

    it "refuses NULL in the database" do
      map = create(:map_state)

      expect do
        MapState.transaction(requires_new: true) { map.update_columns(fog_memory: nil) }
      end.to raise_error(ActiveRecord::NotNullViolation)
    end
  end
end

require "rails_helper"

# Acceptance (Trello l6NFjq2Y "Modele Character"), criteria 3 to 6.
# Contract: spec/factories/characters.rb.
RSpec.describe "Character", type: :model do
  let(:character_class) { "Character".constantize }
  let(:party) { create(:party) }
  let(:attributes) { attributes_for(:character) }

  def build_character(overrides = {})
    build(:character, { party: party }.merge(overrides))
  end

  def points(**values)
    { strength_points: 0, dexterity_points: 0, constitution_points: 0,
      intelligence_points: 0, wisdom_points: 0, charisma_points: 0 }.merge(values)
  end

  def row_for(character, **overrides)
    character.attributes.except("id").merge(overrides).merge(created_at: Time.current, updated_at: Time.current)
  end

  it "accepts a sheet whose points total exactly 6" do
    expect(create(:character, party: party)).to be_persisted
  end

  describe "criterion 3: race, job, bonus skill and negative points" do
    it "refuses a race from another universe than the one of the party, and writes nothing" do
      foreign = create(:race)
      character = build_character(race: foreign)

      expect { character.save }.not_to change(character_class, :count)
      expect(character).not_to be_valid
      expect(character.errors[:race]).not_to be_empty
    end

    it "refuses a job from another universe than the one of the party, and writes nothing" do
      character = build_character(job: create(:job))

      expect { character.save }.not_to change(character_class, :count)
      expect(character.errors[:job]).not_to be_empty
    end

    it "refuses to move a saved sheet to a race of another universe" do
      character = create(:character, party: party)

      expect(character.update(race: create(:race))).to be(false)
      expect(character.reload.race.universe_id).to eq(party.universe_id)
    end

    it "refuses a sheet without a bonus skill" do
      character = build_character(bonus_skill: nil)

      expect { character.save }.not_to change(character_class, :count)
      expect(character.errors[:bonus_skill]).not_to be_empty
    end

    it "refuses a bonus skill outside the pool even by direct insertion (foreign key)" do
      sheet = create(:character, party: party)
      row = row_for(sheet, user_id: create(:user).id, bonus_skill_id: Skill.maximum(:id) + 1000)

      expect { character_class.insert_all([ row ]) }.to raise_error(ActiveRecord::InvalidForeignKey)
    end

    it "refuses a negative point even when the total is still 6, and writes nothing" do
      character = build_character(**points(strength_points: 8, dexterity_points: -2))

      expect { character.save }.not_to change(character_class, :count)
      expect(character).not_to be_valid
    end

    it "refuses a negative point by direct insertion (CHECK constraint)" do
      sheet = create(:character, party: party)
      row = row_for(sheet, user_id: create(:user).id, **points(strength_points: 8, dexterity_points: -2))

      expect { character_class.insert_all([ row ]) }.to raise_error(ActiveRecord::StatementInvalid)
    end
  end

  describe "criterion 4: the points total exactly 6" do
    [ 0, 5, 7 ].each do |total|
      it "refuses a new sheet whose points total #{total}, and writes nothing" do
        character = build_character(**points(strength_points: total))

        expect { character.save }.not_to change(character_class, :count)
        expect(character).not_to be_valid
      end

      it "refuses to modify a saved sheet to a total of #{total} and keeps the stored points" do
        character = create(:character, party: party)

        expect(character.update(**points(strength_points: total))).to be(false)
        expect(character.reload.strength_points).to eq(2)
        expect(character.dexterity_points).to eq(2)
      end

      it "refuses a total of #{total} by direct insertion (CHECK constraint)" do
        sheet = create(:character, party: party)
        row = row_for(sheet, user_id: create(:user).id, **points(strength_points: total))

        expect { character_class.insert_all([ row ]) }.to raise_error(ActiveRecord::StatementInvalid)
      end
    end

    it "accepts any spread of exactly 6 points, on a single characteristic or on all of them" do
      expect(build_character(**points(charisma_points: 6))).to be_valid
      expect(build_character(**points(strength_points: 1, dexterity_points: 1, constitution_points: 1,
                                      intelligence_points: 1, wisdom_points: 1, charisma_points: 1))).to be_valid
    end
  end

  describe "criterion 5: one sheet per account and per party" do
    it "refuses a second sheet of the same account in the same party" do
      first = create(:character, party: party)
      second = build_character(user: first.user)

      expect { second.save }.not_to change(character_class, :count)
      expect(second).not_to be_valid
    end

    it "refuses a second sheet by direct insertion (unique index)" do
      first = create(:character, party: party)

      expect { character_class.insert_all!([ row_for(first) ]) }.to raise_error(ActiveRecord::RecordNotUnique)
    end

    it "accepts the same account in another party" do
      first = create(:character, party: party)

      expect(create(:character, user: first.user)).to be_persisted
    end
  end

  describe "criterion 6: own skills are read on the race and the job, never copied" do
    it "stores no copy of the own skill of the race or of the job" do
      copies = character_class.column_names.grep(/own_skill|racial|race_skill|job_skill/)

      expect(copies).to be_empty
    end

    it "reflects at once the new own skill of the race when the sheet is read again" do
      character = create(:character, party: party)

      character.race.update!(own_skill: "Hears the stone sing.")

      expect(character_class.find(character.id).race.own_skill).to eq("Hears the stone sing.")
    end

    it "reflects at once the new own skill of the job" do
      character = create(:character, party: party)

      character.job.update!(own_skill: "Reads any ledger.")

      expect(character_class.find(character.id).job.own_skill).to eq("Reads any ledger.")
    end
  end

  describe "referential integrity" do
    it "refuses to delete a race or a job used by a sheet" do
      character = create(:character, party: party)

      expect(character.race.destroy).to be(false)
      expect(character.job.destroy).to be(false)
      expect { Race.where(id: character.race_id).delete_all }.to raise_error(ActiveRecord::InvalidForeignKey)
    end
  end
end

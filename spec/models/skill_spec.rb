require "rails_helper"

# Acceptance (Trello qq4i8wcL "Modèle Skill"), criteria 3 and 4. The contract
# (column names, index) is at the top of spec/factories/skills.rb.
RSpec.describe "Skill model", type: :model do
  describe "criterion 3: given the schema of the skills table, when its columns and foreign keys are " \
           "listed, then it holds no reference to a universe: the pool is global" do
    it "has a skills table with a name and an optional description" do
      expect(Skill.table_name).to eq("skills")
      expect(Skill.column_names).to include("name", "description")
    end

    it "has no column referencing a universe" do
      expect(Skill.column_names.grep(/universe/i)).to eq([])
    end

    it "has no foreign key at all, in particular none to the universes table" do
      expect(ActiveRecord::Base.connection.table_exists?("skills")).to be(true)
      foreign_keys = ActiveRecord::Base.connection.foreign_keys("skills")

      expect(foreign_keys.map(&:to_table)).not_to include("universes")
      expect(foreign_keys).to eq([])
    end

    it "declares no association to a universe" do
      associated = Skill.reflect_on_all_associations.map { |reflection| reflection.name.to_s }

      expect(associated.grep(/universe/i)).to eq([])
    end

    it "saves a skill without any universe" do
      expect { Skill.create!(name: "Perception") }.to change(Skill, :count).by(1)
    end
  end

  describe "criterion 4: given two skills whose names differ only by case, or a skill without a name, " \
           "when they are saved, then the second one (or the nameless one) is refused, including by a " \
           "uniqueness constraint in the database" do
    before { Skill.create!(name: "Perception") }

    %w[Perception perception PERCEPTION pErCePtIoN].each do |name|
      it "refuses a second skill named #{name.inspect} with a validation error on the name and no row" do
        skill = Skill.new(name: name)

        expect { expect(skill.save).to be(false) }.not_to change(Skill, :count)
        expect(skill.errors[:name]).to be_present
      end
    end

    it "refuses the case-only duplicate in the database too, when validations are skipped" do
      expect { Skill.new(name: "PERCEPTION").save!(validate: false) }
        .to raise_error(ActiveRecord::RecordNotUnique)
      expect(Skill.count).to eq(1)
    end

    it "refuses the case-only duplicate in the database through a bulk insert" do
      now = Time.current

      expect { Skill.insert_all!([ { name: "perception", created_at: now, updated_at: now } ]) }
        .to raise_error(ActiveRecord::RecordNotUnique)
    end

    it "refuses renaming another skill into a case-only duplicate" do
      other = Skill.create!(name: "Stealth")

      expect(other.update(name: "perception")).to be(false)
      expect(other.reload.name).to eq("Stealth")
    end

    [ nil, "", "   " ].each do |name|
      it "refuses a skill named #{name.inspect} with a validation error on the name and no row" do
        skill = Skill.new(name: name)

        expect { expect(skill.save).to be(false) }.not_to change(Skill, :count)
        expect(skill.errors[:name]).to be_present
      end
    end

    it "refuses a skill without a name in the database too, when validations are skipped" do
      expect { Skill.new(name: nil).save!(validate: false) }.to raise_error(ActiveRecord::NotNullViolation)
    end

    it "accepts a distinct name, with or without a description" do
      expect(Skill.new(name: "Stealth")).to be_valid
      expect(Skill.create!(name: "Survival", description: "Track and forage.").description)
        .to eq("Track and forage.")
    end
  end
end

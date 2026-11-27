require "rails_helper"

# Acceptance (Trello ZIasTWZS "Modèles Race et Métier"), criteria 3, 4 and 5,
# for both models. The contract (column names) is at the top of
# spec/factories/races_and_jobs.rb.
RSpec.describe "Race and Job models", type: :model do
  modifiers = %w[strength_modifier dexterity_modifier constitution_modifier
                 intelligence_modifier wisdom_modifier charisma_modifier]

  let(:game_master) { create(:user) }
  let(:universe) { create(:universe, owner: game_master) }

  # Attributes required on top of this ticket's contract: the hit die of a job
  # (Trello Ll4LUP4e), once its column exists.
  def required_attributes(model)
    model.column_names.include?("hit_die") ? { hit_die: "d8" } : {}
  end

  { "Race" => :race, "Job" => :job }.each do |class_name, factory|
    describe class_name do
      let(:model) { class_name.constantize }

      def build_valid(model, universe, **attributes)
        model.new({ **required_attributes(model), universe: universe, name: "Humain", own_skill: "Adapts quickly." }.merge(attributes))
      end

      describe "criterion 3: given a #{class_name.downcase}, when a non integer modifier (1,5), an empty " \
               "name or an empty own skill is saved, then the record is refused with a validation error" do
        modifiers.each do |column|
          [ 1.5, "1,5", "1.5", "abc" ].each do |value|
            it "refuses #{column} = #{value.inspect} with a validation error on it and no row" do
              record = build_valid(model, universe, column => value)

              expect { expect(record.save).to be(false) }.not_to change(model, :count)
              expect(record.errors[column.to_sym]).to be_present
            end
          end
        end

        [ nil, "", "   " ].each do |value|
          it "refuses a name of #{value.inspect} with a validation error on the name and no row" do
            record = build_valid(model, universe, name: value)

            expect { expect(record.save).to be(false) }.not_to change(model, :count)
            expect(record.errors[:name]).to be_present
          end

          it "refuses an own skill of #{value.inspect} with a validation error on it and no row" do
            record = build_valid(model, universe, own_skill: value)

            expect { expect(record.save).to be(false) }.not_to change(model, :count)
            expect(record.errors[:own_skill]).to be_present
          end
        end

        it "refuses a #{class_name.downcase} without a universe" do
          record = build_valid(model, nil)

          expect(record.save).to be(false)
          expect(record.errors[:universe]).to be_present
        end

        it "accepts signed integer modifiers, negative ones included (Chasseur: Dexterity +3, Charisma -1)" do
          record = build_valid(model, universe, name: "Chasseur", dexterity_modifier: 3, charisma_modifier: -1)

          expect(record.save).to be(true)
          expect(record.reload.dexterity_modifier).to eq(3)
          expect(record.charisma_modifier).to eq(-1)
        end

        it "refuses a missing name in the database too, when validations are skipped" do
          expect { build_valid(model, universe, name: nil).save!(validate: false) }
            .to raise_error(ActiveRecord::NotNullViolation)
        end

        it "refuses a missing own skill in the database too, when validations are skipped" do
          expect { build_valid(model, universe, own_skill: nil).save!(validate: false) }
            .to raise_error(ActiveRecord::NotNullViolation)
        end
      end

      describe "criterion 4: given a new #{class_name.downcase} created without any modifier, when its " \
               "modifiers are read, then the six are 0, and no modifier can target anything but the six " \
               "characteristics (no skill modifier)" do
        it "reads 0 on the six characteristics, in memory and once stored" do
          record = model.create!(**required_attributes(model), universe: universe, name: "Humain", own_skill: "Adapts quickly.")

          modifiers.each do |column|
            expect(record.public_send(column)).to eq(0)
            expect(model.find(record.id).public_send(column)).to eq(0)
          end
        end

        it "stores the six modifiers as NOT NULL integer columns defaulting to 0" do
          modifiers.each do |column|
            definition = model.columns_hash.fetch(column) { raise "missing column #{column}" }

            expect(definition.type).to eq(:integer)
            expect(definition.null).to be(false)
            expect(definition.default.to_s).to eq("0")
          end
        end

        it "has no modifier column other than the six characteristics" do
          expect(model.column_names.grep(/modifier|bonus|malus/i)).to match_array(modifiers)
        end

        it "has no link to the Skill pool: no skill column but the free-text own skill, no association" do
          expect(model.column_names.grep(/skill|competence/i)).to eq([ "own_skill" ])
          associated = model.reflect_on_all_associations.map { |reflection| reflection.name.to_s }
          expect(associated.grep(/skill/i)).to eq([])
        end

        it "keeps the own skill as free text, distinct from the pool" do
          record = model.create!(**required_attributes(model), universe: universe, name: "Forgeron",
                                 own_skill: "Can improve a weapon with gems.")

          expect(model.find(record.id).own_skill).to eq("Can improve a weapon with gems.")
        end

        it "belongs to its universe and may record an optional source universe" do
          source = create(:universe, :official)
          record = model.create!(**required_attributes(model), universe: universe, name: "Elfe", own_skill: "Keen senses.")
          imported = model.create!(**required_attributes(model), universe: universe, source_universe: source, name: "Elfe",
                                   own_skill: "Keen senses.")

          expect(record.universe).to eq(universe)
          expect(record.source_universe).to be_nil
          expect(imported.source_universe).to eq(source)
        end
      end

      describe "criterion 5: given a universe that already holds a #{class_name.downcase} « Humain », when " \
               "its game master creates a second one with the same name but other modifiers, then both " \
               "coexist (no name uniqueness)" do
        before { model.create!(**required_attributes(model), universe: universe, name: "Humain", own_skill: "Adapts quickly.") }

        it "stores a second « Humain » with other modifiers in the same universe" do
          second = build_valid(model, universe, strength_modifier: 2, wisdom_modifier: -1)

          expect(second.save).to be(true)
          expect(model.where(universe: universe, name: "Humain").count).to eq(2)
        end

        it "stores even an identical « Humain » (no uniqueness in the model nor in the database)" do
          expect(build_valid(model, universe).save).to be(true)
          expect { build_valid(model, universe).save!(validate: false) }.not_to raise_error
          expect(model.where(universe: universe, name: "Humain").count).to eq(3)
        end
      end
    end
  end

  describe "criterion 5: a job named like a race stays independent of it" do
    it "stores a race and a job both named « Humain » in the same universe, without any link between them" do
      race = Race.create!(universe: universe, name: "Humain", own_skill: "Adapts quickly.", strength_modifier: 1)
      job = Job.create!(**required_attributes(Job), universe: universe, name: "Humain", own_skill: "Works hard.", charisma_modifier: 2)

      expect(Race.find(race.id).strength_modifier).to eq(1)
      expect(Job.find(job.id).charisma_modifier).to eq(2)
      expect(Race.column_names.grep(/job/i)).to eq([])
      expect(Job.column_names.grep(/race/i)).to eq([])
    end

    it "destroys the race without touching the job of the same name" do
      race = Race.create!(universe: universe, name: "Humain", own_skill: "Adapts quickly.")
      job = Job.create!(**required_attributes(Job), universe: universe, name: "Humain", own_skill: "Works hard.")

      race.destroy!

      expect(Job.exists?(job.id)).to be(true)
    end
  end
end

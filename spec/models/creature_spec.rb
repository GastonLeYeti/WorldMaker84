require "rails_helper"

# Acceptance (Trello HtQqdZSn "Modèle Creature"), criteria 1, 3, 4, 6 and 7.
# Contract: spec/factories/creatures.rb.
RSpec.describe "Creature", type: :model do
  let(:creature_class) { "Creature".constantize }
  let(:universe) { create(:universe) }
  let(:characteristics) { %i[strength dexterity constitution intelligence wisdom charisma] }
  let(:rarities) { %w[common uncommon rare epic legendary] }

  def creature(**attributes) = build(:creature, universe: universe, **attributes)

  # Saves the creature and checks it is refused with an error on the
  # attribute, without any row written.
  def expect_refused_on(record, attribute)
    expect { expect(record.save).to be(false) }.not_to change(creature_class, :count)
    expect(record.errors[attribute]).to be_present
  end

  # Row of the creature as stored, bypassing the model.
  def stored_row(record, columns)
    creature_class.connection.select_one("SELECT #{columns} FROM creatures WHERE id = #{record.id.to_i}")
  end

  # Columns of a valid creature row, for direct insertions.
  def row(**overrides)
    { universe_id: universe.id, name: "Goule", strength: 10, dexterity: 10, constitution: 10,
      intelligence: 10, wisdom: 10, charisma: 10, hit_points: 10, rarity: "common",
      created_at: Time.current, updated_at: Time.current }.merge(overrides)
  end

  describe "criterion 1: given a creature without a name, with a characteristic not an integer or outside 1 to 30, " \
           "hit points not an integer or outside 1 to 999, or a rarity that is not one of the keys, when it is " \
           "validated, then it is invalid with an error on the field and nothing is saved" do
    it "refuses a creature without a name (missing or blank)" do
      [ nil, "", "   " ].each { |name| expect_refused_on(creature(name: name), :name) }
    end

    it "refuses each characteristic at 0 and at 31" do
      characteristics.product([ 0, 31 ]).each do |characteristic, value|
        expect_refused_on(creature(characteristic => value), characteristic)
      end
    end

    it "refuses each characteristic when it is not an integer or missing (1.5, \"2.5\", nil)" do
      characteristics.product([ 1.5, "2.5", nil ]).each do |characteristic, value|
        expect_refused_on(creature(characteristic => value), characteristic)
      end
    end

    it "accepts each characteristic at the bounds 1 and 30" do
      characteristics.product([ 1, 30 ]).each do |characteristic, value|
        expect(creature(characteristic => value)).to be_valid, "#{characteristic} = #{value} refused"
      end
    end

    it "refuses hit points at 0, at 1000, negative, not an integer or missing" do
      [ 0, 1000, -5, 1.5, "2.5", nil ].each { |value| expect_refused_on(creature(hit_points: value), :hit_points) }
    end

    it "accepts hit points at the bounds 1 and 999" do
      [ 1, 999 ].each { |value| expect(creature(hit_points: value)).to be_valid }
    end

    it "refuses a rarity outside the English keys, French labels included (« peu commun », « épique »)" do
      [ "peu commun", "commun", "épique", "légendaire", "Rare", "mythic", "", nil ].each do |rarity|
        expect_refused_on(creature(rarity: rarity), :rarity)
      end
    end

    it "accepts each of the five rarity keys" do
      rarities.each { |rarity| expect(creature(rarity: rarity)).to be_valid }
    end

    it "refuses a French rarity label or a missing name in the database too" do
      expect { creature_class.insert!(row) }.to change(creature_class, :count).by(1)
      expect do
        creature_class.transaction(requires_new: true) { creature_class.insert!(row(name: "Spectre", rarity: "peu commun")) }
      end.to raise_error(ActiveRecord::StatementInvalid)
      expect do
        creature_class.transaction(requires_new: true) { creature_class.insert!(row(name: nil)) }
      end.to raise_error(ActiveRecord::StatementInvalid)
      expect(creature_class.where(universe: universe).pluck(:name)).to eq([ "Goule" ])
    end
  end

  describe "criterion 3: given two creatures of the same name in one universe, when the second is saved" do
    it "refuses the second with an error on the name, and keeps one row only" do
      create(:creature, universe: universe, name: "Basilic")

      expect_refused_on(creature(name: "Basilic"), :name)
      expect(creature_class.where(universe: universe, name: "Basilic").count).to eq(1)
    end

    it "refuses the duplicate in the database too (unique index on universe and name)" do
      create(:creature, universe: universe, name: "Basilic")

      expect do
        creature_class.transaction(requires_new: true) { creature_class.insert!(row(name: "Basilic")) }
      end.to raise_error(ActiveRecord::RecordNotUnique)
      expect(creature_class.where(universe: universe, name: "Basilic").count).to eq(1)
    end

    it "accepts the same name in two different universes" do
      create(:creature, universe: universe, name: "Basilic")
      other = build(:creature, universe: create(:universe), name: "Basilic")

      expect(other.save).to be(true)
      expect(creature_class.where(name: "Basilic").count).to eq(2)
    end
  end

  describe "criterion 4: given a valid creature (6 characteristics, hit points, behavior, rarity, description), " \
           "when it is saved and read again" do
    let(:values) do
      { "name" => "Wyverne des brumes", "description" => "Reptile ailé des falaises.",
        "strength" => 18, "dexterity" => 14, "constitution" => 16, "intelligence" => 5,
        "wisdom" => 12, "charisma" => 7, "hit_points" => 120,
        "behavior" => "Fond sur la proie isolée, fuit sous 20 PV.", "rarity" => "epic" }
    end

    it "restores every value" do
      saved = creature_class.create!(values.merge("universe" => universe))

      read = creature_class.find(saved.id)
      expect(read.attributes.slice(*values.keys)).to eq(values)
    end

    it "is attached to its Universe, with an optional source universe" do
      source = create(:universe, :official)
      saved = create(:creature, universe: universe, source_universe: source)

      read = creature_class.find(saved.id)
      expect(read.universe).to eq(universe)
      expect(read.source_universe).to eq(source)
      expect(create(:creature, universe: universe, source_universe: nil)).to be_persisted
    end

    it "refuses a creature without a universe, in the model and in the database" do
      expect_refused_on(build(:creature, universe: nil), :universe)
      expect do
        creature_class.transaction(requires_new: true) { creature_class.insert!(row(universe_id: nil)) }
      end.to raise_error(ActiveRecord::StatementInvalid)
    end

    it "has no column nor foreign key towards a Party in the schema" do
      connection = creature_class.connection

      expect(connection.columns("creatures").map(&:name).grep(/part(y|ies)/)).to eq([])
      expect(connection.foreign_keys("creatures").map(&:to_table)).to include("universes")
      expect(connection.foreign_keys("creatures").map(&:to_table)).not_to include("parties")
      expect(creature_class.reflect_on_all_associations.map(&:name).grep(/part(y|ies)/)).to eq([])
    end
  end

  describe "criterion 6: given a creature saved with the rarity rare, when the database is read" do
    it "stores the English key rare" do
      saved = create(:creature, universe: universe, rarity: "rare")

      expect(stored_row(saved, "rarity")).to eq("rarity" => "rare")
    end

    it "takes the French labels from config/locales/fr.yml (commun ... légendaire)" do
      labels = rarities.map { |rarity| creature_class.human_attribute_name("rarity.#{rarity}", locale: :fr).downcase }

      expect(labels).to eq([ "commun", "peu commun", "rare", "épique", "légendaire" ])
      rarities.each do |rarity|
        expect(I18n.exists?("activerecord.attributes.creature/rarity.#{rarity}", :fr)).to be(true), "no label for #{rarity}"
      end
    end
  end

  describe "criterion 7: given a behavior of 281 characters or more, when it is validated" do
    it "refuses it with an error on the behavior, and saves nothing" do
      [ "a" * 281, "é" * 281, "a" * 500 ].each { |behavior| expect_refused_on(creature(behavior: behavior), :behavior) }
    end

    it "accepts a behavior of exactly 280 characters, accented ones included, and restores it" do
      [ "a" * 280, "é" * 280 ].each do |behavior|
        saved = creature(name: "Creature #{behavior[0]}", behavior: behavior)

        expect(saved.save).to be(true)
        expect(creature_class.find(saved.id).behavior).to eq(behavior)
      end
    end
  end
end

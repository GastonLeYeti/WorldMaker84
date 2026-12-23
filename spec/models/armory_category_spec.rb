require "rails_helper"

# Acceptance (Trello 3iDPXILm "Armory : catégorie d'objet (arme ou armure) et
# valeur d'armure"), criteria 1 to 3. Contract: spec/factories/armories.rb.
# Database checks are exercised with `insert!`, which skips the validations.
RSpec.describe "Armory category and armor value", type: :model do
  let(:universe) { create(:universe) }

  # Direct write of a row, bypassing the model validations.
  def insert_armory(**attributes)
    Armory.insert!({ universe_id: universe.id, name: "Objet #{SecureRandom.hex(3)}", kind: "melee", range_type: nil,
                     category: "weapon", armor_value: 0, created_at: Time.current, updated_at: Time.current }
                     .merge(attributes))
  end

  def refused_in_database?(**attributes)
    Armory.transaction(requires_new: true) { insert_armory(**attributes) }
    false
  rescue ActiveRecord::StatementInvalid
    true
  end

  describe "criterion 1: given a weapon with an armor value of 2, when it is saved, " \
           "even by a direct write to the database" do
    it "is refused by a validation error on the armor value and nothing is written" do
      weapon = build(:weapon, universe: universe, armor_value: 2)

      expect { weapon.save }.not_to change(Armory, :count)
      expect(weapon.errors[:armor_value]).to be_present
    end

    it "is refused by a validation error when an existing weapon is given an armor value" do
      weapon = create(:weapon, universe: universe)

      expect(weapon.update(armor_value: 2)).to be(false)
      expect(weapon.reload.armor_value).to eq(0)
    end

    it "is refused by a database constraint and nothing is written" do
      expect(refused_in_database?(category: "weapon", armor_value: 2)).to be(true)
      expect(Armory.where(universe_id: universe.id).count).to eq(0)
    end
  end

  describe "criterion 2: given an item without category, with the category « bouclier » (off the list), " \
           "or an armor of value -1, when it is saved" do
    it "refuses an item without category by a validation error" do
      item = build(:armory, universe: universe, category: nil)

      expect(item).not_to be_valid
      expect(item.errors[:category]).to be_present
    end

    it "refuses the category « bouclier » by a validation error, without exception" do
      item = build(:armory, universe: universe)

      expect { item.category = "bouclier" }.not_to raise_error
      expect(item).not_to be_valid
      expect(item.errors[:category]).to be_present
    end

    it "refuses an armor of value -1 by a validation error" do
      armor = build(:armor, universe: universe, armor_value: -1)

      expect(armor).not_to be_valid
      expect(armor.errors[:armor_value]).to be_present
    end

    it "refuses a missing or non-integer armor value by a validation error" do
      expect(build(:armor, universe: universe, armor_value: nil).tap(&:valid?).errors[:armor_value]).to be_present
      expect(build(:armor, universe: universe, armor_value: 1.5).tap(&:valid?).errors[:armor_value]).to be_present
    end

    it "refuses the same values in the database" do
      expect(refused_in_database?(category: nil)).to be(true)
      expect(refused_in_database?(category: "shield")).to be(true)
      expect(refused_in_database?(category: "armor", armor_value: -1)).to be(true)
      expect(refused_in_database?(category: "armor", armor_value: nil)).to be(true)
      expect(Armory.where(universe_id: universe.id).count).to eq(0)
    end
  end

  describe "criterion 3: given an armor of value 3, then a weapon of value 0, when they are saved then reloaded" do
    it "accepts both and reads them back with their category and value" do
      armor = create(:armor, universe: universe, armor_value: 3)
      weapon = create(:weapon, universe: universe, armor_value: 0)

      expect(Armory.find(armor.id).attributes.slice("category", "armor_value"))
        .to eq("category" => "armor", "armor_value" => 3)
      expect(Armory.find(weapon.id).attributes.slice("category", "armor_value"))
        .to eq("category" => "weapon", "armor_value" => 0)
    end

    it "accepts the same rows written directly to the database" do
      expect(refused_in_database?(category: "armor", armor_value: 3)).to be(false)
      expect(refused_in_database?(category: "weapon", armor_value: 0)).to be(false)
    end
  end

  describe "factories" do
    it "builds a valid weapon of armor value 0 and a valid armor" do
      expect(build(:weapon, universe: universe)).to have_attributes(category: "weapon", armor_value: 0, valid?: true)
      expect(build(:armor, universe: universe)).to have_attributes(category: "armor", valid?: true)
      expect(build(:armory, universe: universe)).to have_attributes(category: "weapon", armor_value: 0)
    end
  end
end

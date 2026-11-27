require "rails_helper"

# Acceptance (Trello DHJZ3YGp "Armory : attributs d'arme"), criteria 1, 2,
# 5, 6 and 7. Contract: spec/factories/armories.rb.
RSpec.describe "Armory weapon attributes", type: :model do
  let(:armory_class) { "Armory".constantize }
  let(:universe) { create(:universe) }

  let(:kinds) { %w[melee ranged thrown explosive power] }
  let(:rarities) { %w[common uncommon rare epic legendary] }

  # Saves the armory and checks it is refused with an error on the attribute,
  # without any row written.
  def expect_refused_on(armory, attribute)
    expect { expect(armory.save).to be(false) }.not_to change(armory_class, :count)
    expect(armory.errors[attribute]).to be_present
  end

  def weapon(**attributes) = build(:armory, universe: universe, **attributes)

  describe "criterion 1: given an out-of-list kind or rarity, a malformed damage or a range below 1 or not an " \
           "integer, when it is validated, then it is invalid with an error on the field and nothing is saved" do
    it "refuses a kind outside melee/ranged/thrown/explosive/power, with a validation error and no exception" do
      %w[sword tir Melee].each { |kind| expect_refused_on(weapon(kind: kind), :kind) }
    end

    it "accepts each of the five kinds (with a range type the kind allows)" do
      { "melee" => nil, "ranged" => "targeted", "thrown" => "targeted",
        "explosive" => "area", "power" => "targeted" }.each do |kind, range_type|
        expect(weapon(kind: kind, range_type: range_type)).to be_valid
      end
    end

    it "refuses a rarity outside common/uncommon/rare/epic/legendary, including the French draft labels" do
      [ "mythic", "peu commun", "épique", "Rare" ].each { |rarity| expect_refused_on(weapon(rarity: rarity), :rarity) }
    end

    it "accepts each of the five rarities" do
      rarities.each { |rarity| expect(weapon(rarity: rarity)).to be_valid }
    end

    it "refuses damage not in the NdM or NdM+B format, including a negative bonus (1d8-1, d8, 1d8+)" do
      %w[1d8-1 d8 1d8+ 1d 8 d+1 épée 1d8+-1].each { |damage| expect_refused_on(weapon(damage: damage), :damage) }
    end

    it "accepts damage in the NdM and NdM+B format with B >= 0 (1d8, 2d6+1)" do
      %w[1d8 2d6+1 1d10 2d8+2 1d4+0].each { |damage| expect(weapon(damage: damage)).to be_valid }
    end

    it "refuses a range below 1" do
      [ 0, -1 ].each { |range| expect_refused_on(weapon(range: range), :range) }
    end

    it "refuses a range that is not an integer" do
      [ 1.5, "2.5" ].each { |range| expect_refused_on(weapon(range: range), :range) }
    end

    it "accepts a range of 1 or more" do
      [ 1, 12, 40 ].each { |range| expect(weapon(range: range)).to be_valid }
    end
  end

  describe "criterion 2: given a kind and a range type, when it is validated, then the pair follows the rule " \
           "of the kind" do
    it "refuses a melee weapon with a targeted or area range type, with an error on the range type" do
      %w[targeted area].each do |range_type|
        expect_refused_on(weapon(kind: "melee", range_type: range_type), :range_type)
      end
    end

    it "refuses an explosive without range type or targeted, with an error on the range type" do
      [ nil, "targeted" ].each do |range_type|
        expect_refused_on(weapon(kind: "explosive", range_type: range_type), :range_type)
      end
    end

    it "accepts a melee weapon without range type and an explosive of area" do
      expect(weapon(kind: "melee", range_type: nil)).to be_valid
      expect(weapon(kind: "explosive", range_type: "area")).to be_valid
    end

    it "accepts a ranged or thrown weapon, targeted or of area" do
      %w[ranged thrown].product(%w[targeted area]).each do |kind, range_type|
        expect(weapon(kind: kind, range_type: range_type)).to be_valid
      end
    end

    it "refuses a ranged or thrown weapon without range type (targeted OR area)" do
      %w[ranged thrown].each { |kind| expect_refused_on(weapon(kind: kind, range_type: nil), :range_type) }
    end

    it "accepts a power targeted, of area or without range type" do
      [ "targeted", "area", nil ].each do |range_type|
        expect(weapon(kind: "power", range_type: range_type)).to be_valid
      end
    end

    it "stores a melee weapon without range type: the column accepts NULL but still rejects an unknown value" do
      row = { universe_id: universe.id, name: "Gourdin", kind: "melee", range_type: nil,
              all_races: true, all_jobs: true }

      expect { armory_class.insert!(row) }.to change(armory_class, :count).by(1)
      expect do
        armory_class.transaction(requires_new: true) { armory_class.insert!(row.merge(range_type: "melee")) }
      end.to raise_error(ActiveRecord::StatementInvalid)
    end
  end

  describe "criterion 5: given a valid weapon (ranged, targeted, 1d8, range 12, rare)" do
    it "restores every value once saved and read again" do
      saved = create(:armory, universe: universe, name: "Arc long", kind: "ranged", range_type: "targeted",
                              damage: "1d8", range: 12, rarity: "rare")

      read = armory_class.find(saved.id)
      expect(read.attributes.slice("name", "kind", "range_type", "damage", "range", "rarity"))
        .to eq("name" => "Arc long", "kind" => "ranged", "range_type" => "targeted",
               "damage" => "1d8", "range" => 12, "rarity" => "rare")
    end
  end

  describe "criterion 6: given a weapon without damage, range nor rarity" do
    it "is valid, saved, and read again with empty values" do
      armory = weapon(damage: nil, range: nil, rarity: nil)

      expect(armory).to be_valid
      expect(armory.save).to be(true)
      read = armory_class.find(armory.id)
      expect([ read.damage, read.range, read.rarity ]).to all(be_blank)
    end
  end

  describe "criterion 7: given a saved weapon, when the database is read" do
    it "stores the kind and the rarity as English keys" do
      saved = create(:armory, universe: universe, kind: "thrown", range_type: "area", rarity: "uncommon")

      row = armory_class.connection.select_one("SELECT kind, rarity FROM armories WHERE id = #{saved.id.to_i}")
      expect(row).to eq("kind" => "thrown", "rarity" => "uncommon")
    end

    it "takes a French label of each kind from config/locales/fr.yml" do
      kinds.each do |kind|
        expect(I18n.exists?("activerecord.attributes.armory/kind.#{kind}", :fr)).to be(true), "no label for #{kind}"
      end
    end

    it "takes the French labels of the rarities from config/locales/fr.yml (commun ... légendaire)" do
      labels = rarities.map { |rarity| armory_class.human_attribute_name("rarity.#{rarity}", locale: :fr).downcase }

      expect(labels).to eq([ "commun", "peu commun", "rare", "épique", "légendaire" ])
      rarities.each { |rarity| expect(I18n.exists?("activerecord.attributes.armory/rarity.#{rarity}", :fr)).to be(true) }
    end

    it "converts the rarity labels of the drafts into the keys for the seed loader" do
      conversions = [ "commun", "peu commun", "rare", "épique", "légendaire" ]
                    .index_with { |label| armory_class.rarity_from_label(label) }

      expect(conversions).to eq("commun" => "common", "peu commun" => "uncommon", "rare" => "rare",
                                "épique" => "epic", "légendaire" => "legendary")
    end
  end
end

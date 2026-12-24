require "rails_helper"

# Universe seed loader: item category and armor value (Trello Ez8O9sFC).
RSpec.describe UniverseSeedLoader, :universe_seed, type: :model do
  # The first weapon of the reference folder, turned into +attributes+.
  let(:item_name) { JSON.parse(UniverseSeedHelpers::SEED_FIXTURE.join("weapons.json").read).first.fetch("name") }

  # Folder whose first item keeps only its name and restrictions, plus +attributes+.
  def folder_with_item(**attributes)
    seed_copy do |seed|
      seed.edit_entry("weapons.json", item_name) do |entry|
        entry.slice!("name", "allowed_races", "allowed_jobs")
        entry.merge!(attributes.stringify_keys)
      end
    end
  end

  def loaded_item(folder) = described_class.load!(folder).armories.find_by!(name: item_name)

  it "loads an armor of value 3 as an armor of value 3, with or without a kind" do
    expect(loaded_item(folder_with_item(category: "armor", armor_value: 3)))
      .to have_attributes(category: "armor", armor_value: 3, damage: nil, range: nil, range_type: nil)
    expect(loaded_item(folder_with_item(category: "armor", armor_value: 4, kind: "melee")))
      .to have_attributes(category: "armor", armor_value: 4)
  end

  it "loads every item without category as a weapon of value 0" do
    items = described_class.load!(UniverseSeedHelpers::SEED_FIXTURE).armories

    expect(items.pluck(:category, :armor_value).uniq).to eq([ [ "weapon", 0 ] ])
  end

  it "turns an armor back into a weapon of value 0 when the folder no longer says otherwise" do
    described_class.load!(folder_with_item(category: "armor", armor_value: 3))

    expect(loaded_item(UniverseSeedHelpers::SEED_FIXTURE)).to have_attributes(category: "weapon", armor_value: 0)
  end

  {
    "a weapon with an armor value" => { kind: "melee", armor_value: 2 },
    "an explicit weapon with an armor value" => { category: "weapon", kind: "melee", armor_value: 2 },
    "a negative armor value" => { category: "armor", armor_value: -1 },
    "an armor without value" => { category: "armor" },
    "an unknown category" => { category: "bouclier", kind: "melee", armor_value: 0 },
    "an armor dealing damage" => { category: "armor", armor_value: 2, damage: "1d6" },
    "an armor with a range" => { category: "armor", armor_value: 2, range: 3 },
    "an armor with an area" => { category: "armor", armor_value: 2, area_shape: "circle", area_size: 1 }
  }.each do |label, attributes|
    it "refuses #{label}, naming the item, and writes nothing" do
      folder = folder_with_item(**attributes)

      expect {
        expect { described_class.load!(folder) }
          .to raise_error(described_class::InvalidSeed) { |error| expect(error.message).to include("weapons.json", item_name) }
      }.not_to(change { referential_counts })
    end
  end
end

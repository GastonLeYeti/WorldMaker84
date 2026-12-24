require "rails_helper"

# The copy of an official universe keeps the category and the armor value of
# every item of its arsenal (docs/fiche-personnage.md, defense option B).
RSpec.describe "OfficialUniverseCopier with armors", type: :model do
  let(:official) { create(:universe, :official, name: "Fantasy médiévale") }
  let(:game_master) { create(:user) }

  before do
    create(:armor, universe: official, name: "Cotte de mailles", armor_value: 3)
    create(:weapon, universe: official, name: "Arc long")
  end

  it "copies the category and the armor value of each item" do
    copy = OfficialUniverseCopier.call(universe_id: official.id, owner: game_master)

    copied = copy.armories.order(:name).map { |item| [ item.name, item.category, item.armor_value ] }
    expect(copied).to eq([ [ "Arc long", "weapon", 0 ], [ "Cotte de mailles", "armor", 3 ] ])
  end
end

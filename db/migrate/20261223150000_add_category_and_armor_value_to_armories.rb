# Category of an arsenal item (weapon or armor) and its armor value, summed into
# the defense of the character (docs/fiche-personnage.md, option B). Items that
# existed before become weapons of armor value 0 through the defaults.
class AddCategoryAndArmorValueToArmories < ActiveRecord::Migration[8.1]
  def change
    add_column :armories, :category, :string, null: false, default: "weapon"
    add_column :armories, :armor_value, :integer, null: false, default: 0
    add_check_constraint :armories, "category IN ('weapon', 'armor')", name: "armories_category_known"
    add_check_constraint :armories, "armor_value >= 0", name: "armories_armor_value_not_negative"
    add_check_constraint :armories, "category <> 'weapon' OR armor_value = 0", name: "armories_weapon_without_armor"
  end
end

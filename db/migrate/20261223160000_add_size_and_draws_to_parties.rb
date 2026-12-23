# Settings chosen when a party is created (docs/parties-et-generation.md):
# its size (number of NPCs generated) and, for each section of the referential,
# how many elements the generation draws. A NULL draw means "all of them".
class AddSizeAndDrawsToParties < ActiveRecord::Migration[8.1]
  def change
    add_column :parties, :size, :string, null: false, default: "medium"
    add_column :parties, :weapons_count, :integer, default: 50
    add_column :parties, :creatures_count, :integer, default: 50
    add_check_constraint :parties, "size IN ('small', 'medium', 'large')", name: "parties_size_known"
    add_check_constraint :parties, "weapons_count IS NULL OR weapons_count >= 0", name: "parties_weapons_count_not_negative"
    add_check_constraint :parties, "creatures_count IS NULL OR creatures_count >= 0",
                         name: "parties_creatures_count_not_negative"
  end
end

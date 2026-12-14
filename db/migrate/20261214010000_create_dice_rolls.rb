# Append-only history of the dice rolled at a table, virtual rolls and
# physical entries alike. The closed lists and the JSON shapes are also
# enforced by the database; references are ON DELETE RESTRICT.
class CreateDiceRolls < ActiveRecord::Migration[8.1]
  def change
    create_table :dice_rolls do |t|
      t.references :party, null: false, foreign_key: { on_delete: :restrict }
      t.references :user, null: false, foreign_key: { on_delete: :restrict }
      t.string :mode, null: false
      t.jsonb :composition, null: false
      t.integer :modifier, null: false, default: 0
      t.string :advantage, null: false, default: "none"
      t.integer :advantage_sides
      t.jsonb :dice, null: false
      t.integer :total, null: false
      t.timestamps
    end

    add_index :dice_rolls, %i[party_id created_at id], name: "index_dice_rolls_on_party_and_chronology"
    add_check_constraint :dice_rolls, "mode IN ('virtual', 'physical')", name: "dice_rolls_mode_known"
    add_check_constraint :dice_rolls, "advantage IN ('none', 'advantage', 'disadvantage')",
                         name: "dice_rolls_advantage_known"
    add_check_constraint :dice_rolls, "jsonb_typeof(composition) = 'array' AND jsonb_typeof(dice) = 'array'",
                         name: "dice_rolls_json_arrays"
  end
end

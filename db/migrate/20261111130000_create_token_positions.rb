# Pawn of a character on the principal map of its party: the occupied cell
# (x = column, y = row, row 0 on top). One pawn per character, enforced by the
# unique index; the model validates the grid bounds, walls and the table.
class CreateTokenPositions < ActiveRecord::Migration[8.1]
  def change
    create_table :token_positions do |t|
      t.references :map_state, null: false, foreign_key: { on_delete: :restrict }
      t.references :character, null: false, foreign_key: { on_delete: :restrict }, index: { unique: true }
      t.integer :x, null: false
      t.integer :y, null: false
      t.timestamps
    end

    add_check_constraint :token_positions, "x >= 0 AND y >= 0", name: "token_positions_coordinates_not_negative"
  end
end

# One pawn per cell of a map, enforced by the database (concurrent writers).
# Existing duplicates are never deleted here: the migration aborts and the
# duplicates must be handled by a human decision.
class AddUniqueCellIndexToTokenPositions < ActiveRecord::Migration[8.1]
  def up
    raise_on_duplicate_cells
    add_index :token_positions, %i[map_state_id x y], unique: true, name: "index_token_positions_on_map_state_id_and_x_and_y"
  end

  def down
    remove_index :token_positions, name: "index_token_positions_on_map_state_id_and_x_and_y"
  end

  private

  def raise_on_duplicate_cells
    duplicates = select_value(<<~SQL.squish).to_i
      SELECT COUNT(*) FROM (
        SELECT 1 FROM token_positions GROUP BY map_state_id, x, y HAVING COUNT(*) > 1
      ) AS duplicate_cells
    SQL
    return if duplicates.zero?

    raise "#{duplicates} cell(s) carry several pawns: resolve them manually before adding the unique index"
  end
end

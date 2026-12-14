# History of the cells of the map already seen by the party, one bit per cell
# (see Fog::SeenBitmap). A map has seen nothing when created.
class AddSeenCellsToMapStates < ActiveRecord::Migration[8.1]
  def change
    add_column :map_states, :seen_cells, :binary, null: false, default: ""
  end
end

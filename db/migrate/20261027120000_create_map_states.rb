# Principal map of a party: a square grid whose cells carry a kind, plus the
# start point of the pawns. Cells and start points are JSON arrays validated by
# the model; the database enforces one map per party and the grid bounds.
class CreateMapStates < ActiveRecord::Migration[8.1]
  def change
    create_table :map_states do |t|
      t.references :party, null: false, foreign_key: { on_delete: :restrict }, index: { unique: true }
      t.integer :width, null: false
      t.integer :height, null: false
      t.jsonb :cells, null: false, default: []
      t.jsonb :start_points, null: false, default: []
      t.timestamps
    end

    add_check_constraint :map_states, "width >= 1 AND height >= 1", name: "map_states_dimensions_positive"
    add_check_constraint :map_states, "jsonb_typeof(cells) = 'array' AND jsonb_typeof(start_points) = 'array'",
                         name: "map_states_json_arrays"
  end
end

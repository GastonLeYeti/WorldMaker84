# Game master settings of the fog of war: memory of the fog on or off (one map
# per party) and manual adjustment of the vision radius of a character.
class AddFogSettings < ActiveRecord::Migration[8.1]
  def change
    add_column :map_states, :fog_memory, :boolean, null: false, default: true
    add_column :characters, :vision_adjustment, :integer, null: false, default: 0
    add_check_constraint :characters, "vision_adjustment BETWEEN -10 AND 10", name: "characters_vision_adjustment_range"
  end
end

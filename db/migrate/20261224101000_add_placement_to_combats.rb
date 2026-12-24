# Placement phase of a combat (docs/combat.md): opened at launch when the game
# master asks for it, closed before the first turn. The start cell of a
# character is the origin of the cells its player may choose meanwhile.
class AddPlacementToCombats < ActiveRecord::Migration[8.1]
  def change
    add_column :combats, :placement, :boolean, null: false, default: false
    add_check_constraint :combats, "NOT placement OR current_participant_id IS NULL",
                         name: "combats_placement_without_current_participant"
    add_column :combat_participants, :start_x, :integer
    add_column :combat_participants, :start_y, :integer
    add_check_constraint :combat_participants, "(start_x IS NULL) = (start_y IS NULL)",
                         name: "combat_participants_start_cell_complete"
  end
end

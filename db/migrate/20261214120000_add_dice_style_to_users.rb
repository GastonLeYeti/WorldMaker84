# Adds the account dice style: one of eight named hues and one of four
# finishes (defaults: accent, mat). The closed lists are enforced by the
# database too; they mirror app/frontend/components/dice/diceStyle.js.
class AddDiceStyleToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :dice_color, :string, null: false, default: "accent"
    add_column :users, :dice_finish, :string, null: false, default: "mat"
    add_check_constraint :users,
                         "dice_color IN ('accent', 'graphite', 'ivory', 'forest', 'midnight', 'blood', 'amber', 'violet')",
                         name: "users_dice_color_known"
    add_check_constraint :users, "dice_finish IN ('mat', 'verre', 'metal', 'nacre')",
                         name: "users_dice_finish_known"
  end
end

# Adds the account theme preference: "system" (follow the device, default),
# "light" or "dark". The closed list is enforced by the database too.
class AddThemePreferenceToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :theme_preference, :string, null: false, default: "system"
    add_check_constraint :users, "theme_preference IN ('system', 'light', 'dark')",
                         name: "users_theme_preference_known"
  end
end

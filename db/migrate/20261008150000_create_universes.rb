class CreateUniverses < ActiveRecord::Migration[8.1]
  def change
    create_table :universes do |t|
      t.string :name, null: false
      # Seed universe of the platform: no owner, never modified afterwards.
      t.boolean :official, null: false, default: false
      # Game master who owns the universe; absent exactly when it is official.
      t.references :owner, foreign_key: { to_table: :users, on_delete: :restrict }
      t.timestamps
    end

    add_check_constraint :universes, "official = (owner_id IS NULL)", name: "universes_official_iff_no_owner"
  end
end

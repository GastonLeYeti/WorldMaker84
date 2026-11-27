# Planning data model: game sessions proposed by the game master of a party,
# attendance answers of its members, and per-category e-mail notification
# settings of an account. Every closed list is also checked in the database.
class CreatePlanningTables < ActiveRecord::Migration[8.1]
  def change
    create_game_sessions
    create_game_session_attendances
    create_notification_preferences
  end

  private

  # A session belongs to its party and to its author (the game master).
  # Free text for the location is present for "other" only, and only there.
  def create_game_sessions
    create_table :game_sessions do |t|
      t.references :party, null: false, foreign_key: { on_delete: :restrict }
      t.references :author, null: false, foreign_key: { to_table: :users, on_delete: :restrict }
      t.datetime :starts_at, null: false
      t.integer :duration_minutes, null: false
      t.string :location, null: false
      t.text :location_details
      t.text :message
      t.timestamps
    end

    add_index :game_sessions, :starts_at
    add_check_constraint :game_sessions, "location IN ('online', 'at_gm_home', 'other')",
                         name: "game_sessions_location_known"
    add_check_constraint :game_sessions,
                         "(location = 'other') = (location_details IS NOT NULL AND btrim(location_details) <> '')",
                         name: "game_sessions_location_details_only_for_other"
    add_check_constraint :game_sessions, "duration_minutes > 0", name: "game_sessions_duration_positive"
  end

  # No row means "no answer yet"; one answer per (session, member). Answers go
  # away with their session.
  def create_game_session_attendances
    create_table :game_session_attendances do |t|
      t.references :game_session, null: false, index: false, foreign_key: { on_delete: :cascade }
      t.references :party_membership, null: false, foreign_key: { on_delete: :restrict }
      t.string :status, null: false
      t.timestamps
    end

    add_index :game_session_attendances, [ :game_session_id, :party_membership_id ], unique: true,
              name: "index_game_session_attendances_one_per_member"
    add_check_constraint :game_session_attendances, "status IN ('present', 'maybe', 'absent')",
                         name: "game_session_attendances_status_known"
  end

  # No row means "enabled" (the default for every category); one row per
  # (account, category). Settings go away with their account.
  def create_notification_preferences
    create_table :notification_preferences do |t|
      t.references :user, null: false, index: false, foreign_key: { on_delete: :cascade }
      t.string :category, null: false
      t.boolean :enabled, null: false, default: true
      t.timestamps
    end

    add_index :notification_preferences, [ :user_id, :category ], unique: true
    add_check_constraint :notification_preferences,
                         "category IN ('sessions', 'reminder_24h', 'player_response', 'invitation')",
                         name: "notification_preferences_category_known"
  end
end

# Reminder setting of the game master: whether the players who have not
# answered are reminded 48 h before the session. On unless turned off.
class AddFollowUpEnabledToGameSessions < ActiveRecord::Migration[8.1]
  def change
    add_column :game_sessions, :follow_up_enabled, :boolean, null: false, default: true
  end
end

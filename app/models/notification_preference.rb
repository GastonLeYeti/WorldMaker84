# E-mail notification setting of an account for one category. Without a
# record, the category is enabled: every category is on by default and the
# account turns off the ones it does not want.
class NotificationPreference < ApplicationRecord
  belongs_to :user

  # sessions: session proposed, cancelled or postponed on one of my tables;
  # reminder_24h: reminder 24 h before a session; player_response: a player
  # answered a session I proposed; invitation: invitation to join a party;
  # follow_up: automatic reminder to players who have not answered a session.
  # Stored as text, checked in the database.
  enum :category, {
    sessions: "sessions", reminder_24h: "reminder_24h", player_response: "player_response", invitation: "invitation",
    follow_up: "follow_up"
  }, validate: true

  validates :enabled, inclusion: { in: [ true, false ] }
  validates :category, uniqueness: { scope: :user_id }
end

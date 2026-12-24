# A session ("séance") proposed on a party by its game master: start in UTC,
# indicative duration, location and a free message to the table. Named
# GameSession so that it never collides with the HTTP session of Rails.
class GameSession < ApplicationRecord
  belongs_to :party
  belongs_to :author, class_name: "User"
  has_many :attendances, class_name: "GameSessionAttendance", dependent: :delete_all
  has_many :response_tokens, class_name: "GameSessionResponseToken", dependent: :delete_all

  # Stored as text, checked in the database.
  enum :location, { online: "online", at_gm_home: "at_gm_home", other: "other" }, validate: true

  validates :starts_at, presence: true
  validates :duration_minutes, numericality: { only_integer: true, greater_than: 0 }
  validates :location_details, presence: true, if: :other?
  validates :location_details, absence: true, unless: :other?
  validate :author_leads_the_party

  # Recorded answer of +membership+ to this session ("present", "maybe" or "absent"),
  # or nil when there is none ("sans réponse" for a player, never "absent").
  # Reading never creates a record.
  def response_status_of(membership)
    attendances.find_by(party_membership_id: membership.id)&.status
  end

  # State shown for a member without a recorded answer: the game master, who
  # plans the sessions, is present by default; nil ("sans réponse") for a player.
  def self.default_status_of(membership) = ("present" if membership.gm?)

  # State of +membership+ as everyone at the table reads it.
  def shown_status_of(membership) = response_status_of(membership) || self.class.default_status_of(membership)

  # True once the session has started: answers are closed from then on.
  def started?(now = Time.current) = starts_at <= now

  private

  # Only the game master of the party may propose a session on it.
  def author_leads_the_party
    return if party.nil? || author.nil?

    errors.add(:author, :not_game_master) unless party.role_of(author) == "gm"
  end
end

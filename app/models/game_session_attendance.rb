# Attendance answer of a party member to a game session. The absence of a
# record means "no answer yet", a state distinct from "absent".
class GameSessionAttendance < ApplicationRecord
  belongs_to :game_session
  belongs_to :party_membership

  # Stored as text, checked in the database. Prefixed helpers (status_present?)
  # so that "present" never shadows Object#present?.
  enum :status, { present: "present", maybe: "maybe", absent: "absent" }, prefix: true, validate: true

  validates :party_membership_id, uniqueness: { scope: :game_session_id }
  validate :member_of_the_session_party

  private

  # The member must belong to the party of the session.
  def member_of_the_session_party
    return if game_session.nil? || party_membership.nil?

    errors.add(:party_membership, :other_party) unless party_membership.party_id == game_session.party_id
  end
end

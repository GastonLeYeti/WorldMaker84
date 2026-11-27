# Records the attendance answer of a member to a game session, from the
# application or from an e-mail link. The answer can change until the session
# starts; afterwards nothing is written. Callers authorize the member first and
# pass a membership of the session's party (checked again by the model).
class AttendanceAnswer
  # Returns the recorded status, or nil when the session has already started.
  # Raises ActiveRecord::RecordInvalid for an unknown status.
  def self.record(game_session:, party_membership:, status:, now: Time.current)
    return nil if game_session.started?(now)

    # Savepoint: a unique violation must not abort the caller's transaction.
    GameSessionAttendance.transaction(requires_new: true) do
      attendance = GameSessionAttendance.find_or_initialize_by(game_session: game_session,
                                                               party_membership: party_membership)
      attendance.update!(status: status)
      attendance.status
    end
  rescue ActiveRecord::RecordNotUnique
    # A concurrent request created the answer meanwhile: update that one.
    retry
  end
end

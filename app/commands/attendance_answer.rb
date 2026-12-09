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
      broadcast_after_commit(game_session)
      notify_game_master(game_session, party_membership, attendance) if attendance.status_previously_changed?
      attendance.status
    end
  rescue ActiveRecord::RecordNotUnique
    # A concurrent request created the answer meanwhile: update that one.
    retry
  end

  # Queues the "player answered" e-mail once the answer is really committed;
  # nothing is queued when the transaction is rolled back.
  def self.notify_game_master(game_session, party_membership, attendance)
    return if party_membership.gm?

    ids = { game_session_id: game_session.id, party_membership_id: party_membership.id, status: attendance.status }
    ActiveRecord.after_all_transactions_commit { PlayerResponseMailer.with(**ids).answered.deliver_later }
  end
  private_class_method :notify_game_master

  # One broadcast to the table, sent only once the answer is committed: a
  # rolled back transaction sends nothing.
  def self.broadcast_after_commit(game_session)
    ActiveRecord.after_all_transactions_commit do
      PlanningChannel.broadcast_update(game_session.party_id, PlanningSessionsProjection.attendance_update(game_session))
    end
  end
  private_class_method :broadcast_after_commit
end

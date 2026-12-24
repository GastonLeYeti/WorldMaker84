# Proposal, change and deletion of a session by the game master of a party.
# Callers authorize the game master first. Changing the start (date or hour)
# of a session removes every answer and every answer link of the previous
# start, then queues a new e-mail to each player; any other change keeps them.
# The follow-up setting can be turned on after the proposal (its job is then
# queued once) but not turned off again, so a job is never queued twice.
# Deleting an upcoming session queues a cancellation e-mail to each player,
# once: concurrent deletions of one session are serialized on its row.
# Follow-up and reminder jobs are queued with the start they target and do
# nothing once the session is gone or moved.
class GameSessionPlanning
  ATTRIBUTES = %i[starts_at duration_minutes location location_details message follow_up_enabled].freeze

  # Returns the (possibly invalid) session; the e-mails are queued only once
  # the session is saved.
  def self.propose(party:, author:, attributes:, now: Time.current)
    game_session = GameSession.new(attributes.slice(*ATTRIBUTES).merge(party: party, author: author))
    return game_session unless valid_for_planning?(game_session, now)

    game_session.save!(context: :proposal)
    notify(game_session, :proposed)
    GameSessionReminderJob.schedule(game_session, now: now)
    game_session
  end

  # Returns the session; its errors are filled when the change is refused.
  def self.change(game_session:, attributes:, now: Time.current)
    game_session.assign_attributes(attributes.slice(*ATTRIBUTES))
    moved = game_session.starts_at_changed?
    return game_session unless valid_for_planning?(game_session, now, check_start: moved, check_follow_up: true)
    follow_up_turned_on = game_session.follow_up_enabled_changed? && game_session.follow_up_enabled

    GameSession.transaction do
      game_session.save!(context: :proposal)
      forget_answers(game_session) if moved
    end
    if moved
      notify(game_session, :rescheduled)
      GameSessionReminderJob.schedule(game_session, now: now)
    elsif follow_up_turned_on
      GameSessionReminderJob.schedule(game_session, now: now, kinds: %w[follow_up])
    end
    game_session
  end

  # The e-mail content is frozen before the deletion: the queued jobs never
  # read the session, which is gone by then. A session already started sends
  # nothing. The row is locked first, so that a concurrent deletion waits and
  # then raises ActiveRecord::RecordNotFound, like any already deleted session.
  # The e-mails are queued only once the deletion is committed.
  def self.remove(game_session:, now: Time.current)
    GameSession.transaction do
      game_session.lock!
      party = game_session.party
      details = cancellation_details(game_session) unless game_session.started?(now)
      game_session.destroy!
      ActiveRecord.after_all_transactions_commit { notify_cancellation(party, details) } if details
    end
  end

  def self.cancellation_details(game_session)
    {
      party_name: game_session.party.name,
      starts_at: game_session.starts_at.utc.iso8601,
      location: GameSessionMailer.location_label(game_session)
    }
  end
  private_class_method :cancellation_details

  # Same recipients rule as `notify`; no answer link is issued.
  def self.notify_cancellation(party, details)
    party.party_memberships.player.includes(:user).find_each do |membership|
      user = membership.user
      next if user.deleted? || !user.notification_enabled?(:sessions)

      GameSessionMailer.with(party_membership_id: membership.id, **details).cancelled.deliver_later
    end
  end
  private_class_method :notify_cancellation

  def self.valid_for_planning?(game_session, now, check_start: true, check_follow_up: false)
    game_session.valid?(:proposal)
    game_session.errors.add(:follow_up_enabled, :locked) if check_follow_up && game_session.follow_up_enabled_changed? && !game_session.follow_up_enabled
    game_session.errors.add(:starts_at, :in_the_past) if check_start && game_session.starts_at && game_session.starts_at <= now
    game_session.errors.empty?
  end
  private_class_method :valid_for_planning?

  # Answers and links belong to the previous start.
  def self.forget_answers(game_session)
    game_session.attendances.delete_all
    game_session.response_tokens.delete_all
  end
  private_class_method :forget_answers

  # One asynchronous e-mail per player who kept the "sessions" category; the
  # game master and the deleted accounts get none.
  def self.notify(game_session, kind)
    game_session.party.party_memberships.player.includes(:user).find_each do |membership|
      user = membership.user
      next if user.deleted? || !user.notification_enabled?(:sessions)

      GameSessionMailer.with(game_session_id: game_session.id, party_membership_id: membership.id)
                       .public_send(kind).deliver_later
    end
  end
  private_class_method :notify
end

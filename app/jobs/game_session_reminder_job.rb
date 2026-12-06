# Delivers the follow-up (48 h before a session, to the players who have not
# answered yet) or the reminder (24 h before, to every player who kept the
# "reminder 24 h" category). Jobs are scheduled by GameSessionPlanning with the
# start they were computed for: a session deleted, moved or already started
# since makes the job do nothing, so no e-mail leaves after the fact.
class GameSessionReminderJob < ApplicationJob
  KINDS = {
    "follow_up" => { lead: 48.hours, category: :sessions },
    "reminder" => { lead: 24.hours, category: :reminder_24h }
  }.freeze

  # Queues one job per kind whose deadline is still in the future.
  def self.schedule(game_session, now: Time.current)
    KINDS.each do |kind, settings|
      next if kind == "follow_up" && !game_session.follow_up_enabled?

      deadline = game_session.starts_at - settings[:lead]
      set(wait_until: deadline).perform_later(game_session.id, kind, game_session.starts_at.to_i) if deadline > now
    end
  end

  def perform(game_session_id, kind, start_epoch)
    game_session = GameSession.find_by(id: game_session_id)
    return if game_session.nil? || game_session.starts_at.to_i != start_epoch || game_session.started?
    return if kind == "follow_up" && !game_session.follow_up_enabled?

    settings = KINDS.fetch(kind)
    recipients(game_session, kind, settings[:category]).each do |membership|
      GameSessionMailer.with(game_session_id: game_session.id, party_membership_id: membership.id)
                       .public_send(kind).deliver_later
    end
  end

  private

  # Players only (the game master gets none); the follow-up skips those who
  # answered by the time the job runs.
  def recipients(game_session, kind, category)
    answered = game_session.attendances.pluck(:party_membership_id)
    game_session.party.party_memberships.player.includes(:user).select do |membership|
      user = membership.user
      !user.deleted? && user.notification_enabled?(category) && !(kind == "follow_up" && answered.include?(membership.id))
    end
  end
end

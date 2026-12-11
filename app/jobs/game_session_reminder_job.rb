# Delivers the follow-up (48 h before a session, to the players who have not
# answered yet and kept the "follow_up" category) or the reminder (24 h before,
# to every participant, game master included, who kept the "reminder 24 h"
# category). Jobs are scheduled by GameSessionPlanning with the
# start they were computed for: a session deleted, moved or already started
# since makes the job do nothing, so no e-mail leaves after the fact.
class GameSessionReminderJob < ApplicationJob
  KINDS = {
    "follow_up" => { lead: 48.hours, category: :follow_up },
    "reminder" => { lead: 24.hours, category: :reminder_24h }
  }.freeze

  # Queues one job per requested kind whose deadline is still in the future.
  def self.schedule(game_session, now: Time.current, kinds: KINDS.keys)
    KINDS.slice(*kinds).each do |kind, settings|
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

  # The reminder goes to every participant; the follow-up to the players only,
  # skipping those who answered by the time the job runs.
  def recipients(game_session, kind, category)
    answered = game_session.attendances.pluck(:party_membership_id)
    memberships = game_session.party.party_memberships
    memberships = memberships.player if kind == "follow_up"
    memberships.includes(:user).select do |membership|
      user = membership.user
      !user.deleted? && user.notification_enabled?(category) && !(kind == "follow_up" && answered.include?(membership.id))
    end
  end
end

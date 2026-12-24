# Next session still to come of the loaded party, for the "Partie" tab of a
# player: found through the policy scope and the party of the URL, served by
# the projection of the Planning (allow-list: answers by pseudo, no e-mail).
module NextPartySession
  extend ActiveSupport::Concern

  private

  # Hash of the projection, or nil when no session is to come.
  def next_party_session
    upcoming = policy_scope(GameSession).merge(party_scoped(GameSession)).where("game_sessions.starts_at > ?", Time.current)
    sessions = upcoming.includes(PlanningSessionsProjection::PRELOAD).order(:starts_at, :id).limit(1)
    PlanningSessionsProjection.call(sessions, user: current_user).first
  end
end

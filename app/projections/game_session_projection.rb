# Explicit allow-list of the fields of a session sent to the client: no author,
# no e-mail address, no answer of any member.
class GameSessionProjection
  def self.call(game_session)
    { id: game_session.id,
      starts_at: game_session.starts_at.utc.iso8601,
      duration_minutes: game_session.duration_minutes,
      location: game_session.location,
      location_details: game_session.location_details,
      message: game_session.message,
      follow_up_enabled: game_session.follow_up_enabled }
  end
end

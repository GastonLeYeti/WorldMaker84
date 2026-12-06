# Explicit allow-list of what the Planning shows of the sessions of every table
# of one account. The detail of the answers (who answered what) is served to
# every member of the table, game master and players alike. No e-mail address,
# no author, no other attribute of an account than the pseudo and the readable
# identifier (PublicAccountProjection).
#
# The sessions must come from GameSessionPolicy::Scope. Everything is read from
# preloaded associations: no query per session nor per member.
class PlanningSessionsProjection
  # Eager loading to apply to the relation of sessions given to .call.
  PRELOAD = { attendances: [], party: { party_memberships: :user } }.freeze

  def self.call(sessions, user:)
    sessions = sessions.to_a
    roles = PartyMembership.where(user_id: user.id, party_id: sessions.map(&:party_id).uniq).pluck(:party_id, :role).to_h
    sessions.map { |game_session| new(game_session, roles.fetch(game_session.party_id)).to_h(user) }
  end

  # Message pushed to the whole table when an answer is recorded: the counts
  # and the nominative detail (pseudo and status), computed with the rule of
  # the Planning read. Nothing else leaves: no e-mail, no account id, no
  # readable identifier. The session is read afresh to see the new answer.
  def self.attendance_update(game_session)
    new(GameSession.includes(PRELOAD).find(game_session.id), nil).attendance_update
  end

  def initialize(game_session, role)
    @game_session = game_session
    @role = role
  end

  def to_h(user)
    entries = member_entries
    own = entries.find { |entry| entry[:user_id] == user.id }
    session_hash.merge(role: @role, own_status: own&.fetch(:status), counts: counts(entries),
                       members: entries.map { |entry| entry.slice(:pseudo, :readable_id, :status) })
  end

  def attendance_update
    entries = member_entries
    { event: "attendance_updated", game_session_id: @game_session.id, counts: counts(entries),
      members: entries.map { |entry| entry.slice(:pseudo, :status) } }
  end

  private

  def session_hash
    party = @game_session.party
    { id: @game_session.id,
      starts_at: @game_session.starts_at.utc.iso8601,
      duration_minutes: @game_session.duration_minutes,
      location: @game_session.location,
      location_details: @game_session.location_details,
      message: @game_session.message,
      party: { id: party.id, name: party.name } }
  end

  # One entry per member, the game master first. "No answer" is nil, except
  # for the game master who is present by default.
  def member_entries
    answers = @game_session.attendances.index_by(&:party_membership_id)
    @game_session.party.party_memberships.sort_by { |membership| [ membership.gm? ? 0 : 1, membership.id ] }.map do |membership|
      status = answers[membership.id]&.status
      status ||= "present" if membership.gm?
      PublicAccountProjection.call(membership.user).merge(status: status, user_id: membership.user_id)
    end
  end

  def counts(entries)
    tally = entries.map { |entry| entry[:status] }.tally
    { present: tally.fetch("present", 0), maybe: tally.fetch("maybe", 0), absent: tally.fetch("absent", 0),
      no_response: tally.fetch(nil, 0) }
  end
end

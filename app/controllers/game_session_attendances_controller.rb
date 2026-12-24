# Own attendance answer of the signed-in member to a session of his party
# (JSON). Mutation over HTTP with CSRF; the party is loaded through PartyScoped
# (404 for a stranger) and the session through both the policy scope and the
# party of the URL (a session of another party is a 404 too). The member is
# always the current user's membership. A membership id sent in the request
# never selects anybody: naming the game master, or a player when the sender is
# the game master, is refused; any other one is ignored.
class GameSessionAttendancesController < ApplicationController
  include PartyScoped

  before_action :load_game_session

  # GET /parties/:party_id/game_sessions/:game_session_id/attendance
  def show
    authorize @game_session, :show?
    render json: { status: @game_session.shown_status_of(current_membership) }
  end

  # PUT /parties/:party_id/game_sessions/:game_session_id/attendance
  def update
    authorize @game_session, :answer?
    return refuse(:other_member) if answers_for_another?

    status = requested_status
    return refuse(:invalid_status) unless GameSessionAttendance.statuses.key?(status)

    recorded = AttendanceAnswer.record(game_session: @game_session, party_membership: current_membership, status: status)
    return refuse(:started) if recorded.nil?

    render json: { status: recorded }
  end

  private

  def load_game_session
    @game_session = policy_scope(GameSession).merge(party_scoped(GameSession)).find(params[:game_session_id])
  end

  def current_membership
    @current_membership ||= party.party_memberships.find_by!(user_id: current_user.id)
  end

  # True when the request names, at the top level or under `attendance`, a
  # member for whom the sender must be told he cannot answer.
  def answers_for_another?
    named = [ params[:party_membership_id], params.dig(:attendance, :party_membership_id) ]
    named.select! { |id| id.is_a?(String) || id.is_a?(Integer) }
    others = party.party_memberships.where(id: named).where.not(id: current_membership.id)
    (current_membership.gm? ? others : others.gm).exists?
  end

  # Only the status is read; anything but a string is no status.
  def requested_status
    status = params.dig(:attendance, :status)
    status.is_a?(String) ? status : nil
  end

  def refuse(key)
    render json: { error: I18n.t("attendances.errors.#{key}") }, status: :unprocessable_content
  end
end

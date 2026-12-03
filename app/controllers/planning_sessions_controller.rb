# Planning read: sessions of every table of the signed-in account (the ones it
# leads and the ones it plays), as JSON through PlanningSessionsProjection.
# JSON rather than server-rendered HTML: the Planning screen is a React island
# that needs the whole allow-listed payload (calendar and list). Read only.
# The only filters are the server clock and the validated `month` parameter;
# a party or account identifier in the request is never read.
class PlanningSessionsController < ApplicationController
  MONTH_FORMAT = /\A(\d{4})-(0[1-9]|1[0-2])\z/

  # GET /planning/sessions            upcoming sessions, ascending start
  # GET /planning/sessions?month=YYYY-MM  sessions of that UTC month
  def index
    sessions = policy_scope(GameSession).includes(PlanningSessionsProjection::PRELOAD).order(:starts_at, :id)
    return render_invalid_month if params.key?(:month) && month_range.nil?

    sessions = month_range ? sessions.where(starts_at: month_range) : sessions.where("game_sessions.starts_at > ?", Time.current.utc)
    render json: { sessions: PlanningSessionsProjection.call(sessions, user: current_user) }
  end

  private

  # UTC bounds [first instant of the month, first instant of the next one), or
  # nil when the parameter is not a valid "YYYY-MM".
  def month_range
    return @month_range if defined?(@month_range)

    match = MONTH_FORMAT.match(params[:month].to_s)
    return @month_range = nil unless match

    first = Time.utc(match[1].to_i, match[2].to_i)
    @month_range = first...first.next_month
  end

  def render_invalid_month
    render json: { error: "invalid_month" }, status: :bad_request
  end
end

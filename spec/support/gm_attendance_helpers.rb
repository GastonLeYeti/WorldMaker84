# Helpers for the "Réponse de présence du MJ" acceptance specs (server side of
# the game master's own answer to a session of the party he leads).
#
# Contract asked of the developer, on the existing entry points:
# - `GET /parties/:party_id/game_sessions/:game_session_id/attendance` returns
#   `{ "status": "present" }` to the game master with no recorded answer, as the
#   Planning read already does; reading creates no record. A player with no
#   answer still gets null, also when he leads another party;
# - `PUT` on the same path is refused with a 4xx, and records nothing at all,
#   when a player sends the id of another member as `party_membership_id`, at
#   the top level or under `attendance`: neither the game master's answer nor
#   the sender's own answer is written.
module GmAttendanceHelpers
  include AttendanceResponseHelpers
  include ActiveJob::TestHelper

  JSON_HEADERS = { "ACCEPT" => "application/json" }.freeze

  # The two places where a request can name a membership.
  FORGED_PARAMETERS = {
    "under attendance" => ->(id) { { attendance: { status: "absent", party_membership_id: id } } },
    "at the top level" => ->(id) { { party_membership_id: id, attendance: { status: "absent" } } }
  }.freeze

  def gm_membership_of(party) = PartyMembership.gm.find_by!(party: party)

  # Signs in another account in a fresh integration session.
  def switch_to(user)
    reset!
    sign_in_as(user)
  end

  def record_answer(game_session, membership, status)
    create(:game_session_attendance, game_session: game_session, party_membership: membership, status: status)
  end

  # Own status served by the attendance route to the signed-in member.
  def own_answer_body(game_session)
    get attendance_path(game_session), headers: JSON_HEADERS
    response.parsed_body
  end

  # Session as served by the Planning read to the signed-in account.
  def planning_entry(game_session)
    get "/planning/sessions", headers: JSON_HEADERS
    expect(response).to have_http_status(:ok)
    response.parsed_body.fetch("sessions").find { |entry| entry.fetch("id") == game_session.id }
  end

  def status_in(entry, user)
    entry.fetch("members").find { |member| member.fetch("readable_id") == user.readable_id }.fetch("status")
  end

  # PUT of raw parameters with a valid CSRF token.
  def put_attendance(game_session, params, token:, headers: JSON_HEADERS)
    put attendance_path(game_session), params: params, headers: headers.merge("X-CSRF-Token" => token)
  end

  # Change of the session by the signed-in game master.
  def patch_session(game_session, attributes)
    patch "/parties/#{game_session.party_id}/game_sessions/#{game_session.id}",
          params: { game_session: attributes }, headers: JSON_HEADERS.merge("X-CSRF-Token" => session_csrf_token)
    expect(response).to have_http_status(:success)
  end

  def mail_jobs = enqueued_jobs.select { |job| job["job_class"] == "ActionMailer::MailDeliveryJob" }

  def expect_client_error = expect(response.status).to(be_between(400, 499))

  def expect_no_email_address_of(*users)
    users.each { |user| expect(response.body).not_to include(user.email) }
    expect(response.body).not_to include("@")
  end
end

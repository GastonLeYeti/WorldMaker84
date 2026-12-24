# Helpers for the "Réponse de présence à une séance" specs (signed single-use
# link without session, and answer from the application).
#
# Contract asked of the developer (the ticket leaves the names free, the specs
# need fixed ones). Classes
# are only referenced inside methods, so an absent feature makes the examples
# fail instead of breaking the suite load.
#
# - Issuing (service used by the e-mail tickets):
#   `GameSessionResponseToken.issue(game_session:, party_membership:, status:)`
#   returns the token as a String (the secret carried by the link). `status`
#   is the proposed answer: "present" or "absent" only; "maybe" raises an
#   error. Every call returns a distinct token.
# - Public entry point, without account and without session:
#   `GET /seances/reponse/:token`. Either the answer is recorded right away, or
#   the page shows a confirmation form (a form whose action starts with
#   `/seances/reponse`) to submit with POST: both are accepted by the specs
#   (the choice is the developer's, justified in the PR). The final response
#   (after the optional POST and redirects) is the "result page"; it is the
#   same for any unknown, forged, expired, consumed or orphan token.
# - Recording: `GameSessionAttendance` for (session, membership) of the token,
#   with the status of the token; created, or updated when one already exists.
#   A consumed token records nothing more.
# - Application, member of the party only, JSON, CSRF and Pundit, party loaded
#   through PartyScoped (404 outside the table):
#   `PUT /parties/:party_id/game_sessions/:game_session_id/attendance` with
#   `attendance[status]` in present / maybe / absent: answers for the current
#   user only (any membership id sent is ignored or refused); success 2xx;
#   refused with a 4xx once the session has started;
#   `GET` on the same path returns `{ "status": "present" | "maybe" | "absent" | null }`
#   (null = sans réponse, never for the game master: present by default),
#   nothing else.
module AttendanceResponseHelpers
  include ActiveSupport::Testing::TimeHelpers

  STATUS_PATTERNS = { present: /\Apresent/, maybe: /maybe|peut/, absent: /absent/ }.freeze
  VARIABLE_HEADERS = %w[location content-type cache-control].freeze

  def now = Time.utc(2026, 10, 20, 12, 0)
  def starts_at = Time.utc(2026, 11, 7, 18, 0)

  # Own small helpers: PlanningHelpers is not included in request specs, its
  # `create_session` overriding the one of ActionDispatch integration tests.
  def status_key(name) = GameSessionAttendance.statuses.keys.find { |key| key.match?(STATUS_PATTERNS.fetch(name)) }

  def new_game_session(party:, author:, **attributes)
    GameSession.new({ party: party, author: author, starts_at: starts_at, duration_minutes: 180,
                      location: GameSession.locations.keys.find { |key| key.match?(/online|en_ligne/) } }.merge(attributes)).tap(&:save!)
  end

  def new_player(party) = create(:party_membership, :player, party: party)

  def token_service = GameSessionResponseToken

  def issue_token(game_session, membership, status = "present")
    token_service.issue(game_session: game_session, party_membership: membership, status: status)
  end

  def link_path(token) = "/seances/reponse/#{token}"

  # Party with a game master, a future session and `players` players.
  def table_with_session(players: 2, at: starts_at)
    party = create(:party)
    gm = create(:user)
    create(:party_membership, :game_master, party: party, user: gm)
    game_session = new_game_session(party: party, author: gm, starts_at: at)
    [ party, gm, game_session, Array.new(players) { new_player(party) } ]
  end

  # Follows the link like a mail client would, through the optional
  # confirmation form, then the redirects; returns the final response.
  def follow_link(token, params = {})
    get link_path(token), params: params
    form = response.successful? && Nokogiri::HTML(response.body).at_css("form[action^='/seances/reponse']")
    submit_confirmation(form, params) if form
    follow_redirect! while response.redirect? && (@hops = @hops.to_i + 1) < 4
    @hops = 0
    response
  end

  def submit_confirmation(form, params)
    fields = form.css("input[name]").to_h { |input| [ input["name"], input["value"] ] }
    post form["action"], params: fields.merge(params)
  end

  # What must be identical between two refusals: status, body and the stable
  # headers, once the CSRF tokens, nonces and the presented token are removed.
  def fingerprint(token)
    scrub = ->(text) { text.to_s.gsub(token, "TOKEN").gsub(/csrf-token" content="[^"]*"/, "").gsub(/nonce="[^"]*"/, "")
                       .gsub(/'nonce-[^']*'/, "").gsub(/name="csp-nonce" content="[^"]*"/, "") }
    headers = VARIABLE_HEADERS.to_h { |name| [ name, scrub.call(response.headers[name]) ] }
    [ response.status, scrub.call(response.body).gsub(/name="authenticity_token" value="[^"]*"/, ""), headers ]
  end

  def attendance_rows = GameSessionAttendance.order(:id).pluck(:game_session_id, :party_membership_id, :status)

  def status_of(game_session, membership)
    GameSessionAttendance.where(game_session_id: game_session.id, party_membership_id: membership.id).pick(:status)
  end

  def sign_in_as(user)
    get "/users/sign_in"
    token = response.body[/name="authenticity_token" value="([^"]+)"/, 1]
    post "/users/sign_in", params: { authenticity_token: token, user: { email: user.email, password: valid_password } }
  end

  def session_csrf_token
    get "/users/edit"
    response.body[/name="csrf-token" content="([^"]+)"/, 1]
  end

  def attendance_path(game_session, party = game_session.party)
    "/parties/#{party.id}/game_sessions/#{game_session.id}/attendance"
  end

  def answer(game_session, status, token: session_csrf_token, extra: {}, party: game_session.party)
    headers = { "ACCEPT" => "application/json" }
    headers["X-CSRF-Token"] = token if token
    put attendance_path(game_session, party), params: { attendance: { status: status }.merge(extra) }, headers: headers
  end
end

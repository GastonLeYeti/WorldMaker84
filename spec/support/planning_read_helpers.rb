# Helpers for the "Lecture serveur du Planning" acceptance specs (sessions of
# every table of the signed-in account, upcoming and by month).
#
# Contract asked of the developer (the ticket leaves the route and the format
# free, the specs need fixed ones). Classes are only referenced inside methods,
# so an absent feature makes the examples fail instead of breaking the load.
#
# - Route, signed-in account only, JSON (`Accept: application/json`):
#   `GET /planning/sessions`               upcoming sessions (start after now),
#                                          sorted by ascending start;
#   `GET /planning/sessions?month=YYYY-MM` sessions of that month, bounds in
#                                          UTC, past days included.
#   An invalid month ("2026-13", "abc", empty value) is a client error (4xx).
#   Any other parameter (party_id, user_id...) has no effect. An anonymous
#   visitor is redirected to the sign-in page (or gets a 401 in JSON).
# - Body: `{ "sessions": [ ... ] }` (a top-level "month" entry is tolerated).
#   Each session has exactly these keys (allow-list):
#     id, starts_at (UTC ISO 8601), duration_minutes, location,
#     location_details, message,
#     party      { id, name }
#     role       role of the account on that table: key of PartyMembership.roles
#                ("gm" or "player")
#     own_status own answer: "present" | "maybe" | "absent" | null (sans réponse)
#     counts     { present, maybe, absent, no_response } (integers)
#     members    [ { pseudo, readable_id, status } ], status as own_status.
#   The game master with no recorded answer counts as "present".
module PlanningReadHelpers
  include ActiveSupport::Testing::TimeHelpers

  PATH = "/planning/sessions".freeze
  # Password of the :user factory (spec/factories/users.rb).
  FACTORY_PASSWORD = "correct horse battery staple".freeze
  JSON_HEADERS = { "ACCEPT" => "application/json" }.freeze

  SESSION_KEYS = %w[id starts_at duration_minutes location location_details message party role own_status counts
                    members].freeze
  PARTY_KEYS = %w[id name].freeze
  MEMBER_KEYS = %w[pseudo readable_id status].freeze
  COUNT_KEYS = %w[present maybe absent no_response].freeze
  TOP_LEVEL_KEYS = %w[sessions month].freeze
  IGNORED_SQL_NAMES = %w[SCHEMA CACHE TRANSACTION].freeze

  def read_upcoming(**extra) = get(PATH, params: extra, headers: JSON_HEADERS)
  def read_month(month, **extra) = get(PATH, params: { month: month }.merge(extra), headers: JSON_HEADERS)

  def body_json = JSON.parse(response.body)
  def sessions_json = body_json.fetch("sessions")
  def session_ids = sessions_json.map { |entry| entry.fetch("id") }
  def session_json(game_session) = sessions_json.find { |entry| entry.fetch("id") == game_session.id }

  def sign_in_as(user)
    get "/users/sign_in"
    token = response.body[/name="authenticity_token" value="([^"]+)"/, 1]
    post "/users/sign_in", params: { authenticity_token: token, user: { email: user.email, password: FACTORY_PASSWORD } }
  end

  # Signs in another account in a fresh integration session.
  def switch_to(user)
    reset!
    sign_in_as(user)
  end

  def role_key(name) = PartyMembership.roles.keys.find { |key| key.match?(name == :gm ? /\A(gm|mj|game_master)\z/ : /\A(player|joueur)\z/) }
  def status_key(name) = GameSessionAttendance.statuses.keys.find { |key| key.match?({ present: /\Apresent/, maybe: /maybe|peut/, absent: /absent/ }.fetch(name)) }
  def online = GameSession.locations.keys.find { |key| key.match?(/online|en_ligne/) }

  # A party led by +gm+ (a new account when nil).
  def party_led_by(gm = nil, name: nil)
    party = name ? create(:party, name: name) : create(:party)
    create(:party_membership, :game_master, party: party, user: gm || create(:user))
    party
  end

  def join_as_player(party, user = create(:user)) = create(:party_membership, :player, party: party, user: user)

  def gm_of(party) = PartyMembership.find_by!(party: party, role: role_key(:gm)).user

  def session_on(party, starts_at:, **attributes)
    GameSession.create!({ party: party, author: gm_of(party), starts_at: starts_at, duration_minutes: 180,
                          location: online }.merge(attributes))
  end

  def answer(game_session, membership, name)
    GameSessionAttendance.create!(game_session: game_session, party_membership: membership, status: status_key(name))
  end

  # Number of SQL statements sent to the database while the block runs
  # (schema, cache and transaction statements excluded).
  def count_sql_queries(&block)
    count = 0
    counter = lambda do |_name, _start, _finish, _id, payload|
      next if payload[:cached] || IGNORED_SQL_NAMES.include?(payload[:name])
      next if payload[:sql].match?(/\A\s*(BEGIN|COMMIT|ROLLBACK|SAVEPOINT|RELEASE)/i)

      count += 1
    end
    ActiveSupport::Notifications.subscribed(counter, "sql.active_record", &block)
    count
  end
end

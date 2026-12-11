# Helpers for the planning data model specs.
#
# Contract asked of the developer (stated in the ticket comment). The ticket
# leaves the name of the "séance" entity free; the specs follow the names of
# docs/decisions-stack-technique.md (GameSession, GameSessionAttendance), the
# ticket forbidding only `Session`:
# - `GameSession`: belongs_to :party and :author (class User); attributes
#   `starts_at` (datetime, UTC), `duration_minutes` (integer), `location`
#   (enum: online / at_gm_home / other), `location_details` (text, present only
#   for "other"), `message` (text, optional); table game_sessions;
# - `GameSessionAttendance`: belongs_to :game_session and :party_membership;
#   `status` enum present / maybe / absent; one row per (session, membership),
#   unique in the database; no row = "sans réponse";
#   `GameSession#response_status_of(membership)` returns "present", "maybe",
#   "absent", or nil for "sans réponse" (never "absent");
# - `NotificationPreference`: belongs_to :user; `category` enum with exactly
#   five keys (sessions, reminder_24h, player_response, invitation,
#   follow_up — the automatic follow-up of non-respondents); `enabled`
#   boolean; one row per (user, category), unique in the database; no row =
#   enabled; `User#notification_enabled?(category)` reads the setting.
# Enum keys are looked up by pattern so that accents or synonyms ("rappel",
# "chez_le_mj"...) are tolerated; every value is refused outside its list by
# the model AND by the database.
module PlanningHelpers
  PATTERNS = {
    location: { online: /online|en_ligne/, gm_home: /gm|mj/, other: /other|autre/ },
    status: { present: /\Apresent\z|\Apresente?\z/, maybe: /maybe|peut/, absent: /absent/ },
    category: { sessions: /session|seance/, reminder: /24|rappel/, response: /response|reply|answer|reponse/,
                invitation: /invitation|invite/, follow_up: /follow|relance/ }
  }.freeze

  def enum_key(model, attribute, name)
    model.public_send(attribute.to_s.pluralize).keys.find { |key| key.match?(PATTERNS.fetch(attribute).fetch(name)) }
  end

  def location_key(name) = enum_key(GameSession, :location, name)
  def status_key(name) = enum_key(GameSessionAttendance, :status, name)
  def category_key(name) = enum_key(NotificationPreference, :category, name)
  def category_keys = NotificationPreference.categories.keys

  def create_gm_party
    party = create(:party)
    gm = create(:user)
    create(:party_membership, :game_master, party: party, user: gm)
    [ party, gm ]
  end

  # Upcoming start, relative to the (possibly frozen) clock: a fixed date would
  # become past and the session would count as started.
  def upcoming_starts_at = 3.weeks.from_now.utc.change(hour: 18)

  def build_session(party:, author:, **attributes)
    GameSession.new({ party: party, author: author, starts_at: upcoming_starts_at, duration_minutes: 180,
                      location: location_key(:online) }.merge(attributes))
  end

  def create_session(party:, author:, **attributes)
    build_session(party: party, author: author, **attributes).tap(&:save!)
  end

  def add_player(party)
    create(:party_membership, :player, party: party)
  end

  # True when attempting the block is refused by validation or by the enum guard.
  def refused_by_model?
    result = yield
    result.respond_to?(:persisted?) ? !result.persisted? : result == false
  rescue ActiveRecord::RecordInvalid, ActiveRecord::RecordNotSaved, ActiveRecord::RecordNotUnique, ArgumentError
    true
  end

  # Value stored in the database for an enum key (string or integer).
  def stored(model, attribute, key) = model.public_send(attribute.to_s.pluralize).fetch(key)

  def stored_out_of_list(model, attribute)
    model.columns_hash.fetch(attribute.to_s).type == :integer ? 99 : "unlisted"
  end

  def quote(value) = ActiveRecord::Base.connection.quote(value)

  # Direct SQL insertion (no validation, no callback): only the database refuses.
  # Wrapped in a savepoint: a refused statement (constraint violation) must not
  # abort the transaction of the example, which keeps reading afterwards. The
  # database error still propagates to the caller.
  def insert_sql(table, values)
    columns = values.keys.join(", ")
    literals = values.values.map { |value| value == :now ? "NOW()" : quote(value) }.join(", ")
    connection = ActiveRecord::Base.connection
    connection.transaction(requires_new: true) do
      connection.execute("INSERT INTO #{table} (#{columns}, created_at, updated_at) VALUES (#{literals}, NOW(), NOW())")
    end
  end

  def session_row(party:, author:, **overrides)
    { party_id: party.id, author_id: author.id, starts_at: upcoming_starts_at, duration_minutes: 180,
      location: stored(GameSession, :location, location_key(:online)), location_details: nil, message: nil }.merge(overrides)
  end

  def insert_session_sql(**args) = insert_sql(GameSession.table_name, session_row(**args))

  def attendance_row(game_session:, membership:, status:)
    { game_session_id: game_session.id, party_membership_id: membership.id, status: status }
  end

  def insert_attendance_sql(**args) = insert_sql(GameSessionAttendance.table_name, attendance_row(**args))

  def preference_row(user:, category:, enabled: true)
    { user_id: user.id, category: category, enabled: enabled }
  end

  def insert_preference_sql(**args) = insert_sql(NotificationPreference.table_name, preference_row(**args))
end

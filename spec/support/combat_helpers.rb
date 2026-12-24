# Helpers for the acceptance specs of the server side of combat: creatures on
# the map, current hit points, encounter, initiative, turns, action economy and
# movement (docs/combat.md, docs/fiche-personnage.md,
# docs/carte-et-brouillard-de-guerre.md, docs/vue-tv.md).
#
# Contract asked of the developer (the ticket leaves the names free, the specs
# need fixed ones). Every route lives under /parties/:party_id, is loaded
# through PartyScoped and Pundit (a denied or foreign record is a 404, never a
# 403), mutations are JSON requests protected by CSRF, and every refusal
# answers 4xx JSON `{ "errors" => [String, ...] }` (422) or 404 and changes
# nothing, broadcasts nothing. The role is read from PartyMembership only.
#
# Domain (pure Ruby, app/domain/rules)
# - `Rules::HitPoints.apply(current:, max:, delta:)` -> Integer, current + delta
#   bounded to 0..max;
# - `Rules::HitPoints.state(current:, max:)` -> nil (unhurt or above half),
#   "wounded" (current <= 50 % of max), "critical" (<= 25 %), "down" (0);
# - `Rules::Movement::CELLS_PER_TURN` = 6 and
#   `Rules::Movement.distance([x1, y1], [x2, y2])` -> grid distance, a diagonal
#   step counting for one cell (max of |dx| and |dy|);
# - the initiative is `Rules::Initiative` (existing), rolled with SecureRandom
#   (one `SecureRandom.rand(1..20)` per participant, through Rules::Dice).
#
# Creatures on the map
# - model `CreatureToken` (table `creature_tokens`): `belongs_to :map_state`,
#   `belongs_to :creature`, integer `x`, `y`, `number`, `current_hit_points`.
#   On create the model sets `number` (1 for the first instance of a creature
#   on the map, then the next free number) and `current_hit_points` (the
#   `hit_points` of the creature). `#name` is "<creature name> <number>"
#   (« Loup des brumes 2 »), `#max_hit_points` is the creature's hit points.
#   Validations: the creature belongs to the universe of the party of the
#   map; the cell is inside the grid, not a wall, holds no pawn and no other
#   creature token. Database: CHECK current_hit_points >= 0.
# - `POST   /parties/:party_id/creature_tokens`      { creature_id, x, y } -> 201
#   `PATCH  /parties/:party_id/creature_tokens/:id`  { x, y }              -> 2xx
#   `DELETE /parties/:party_id/creature_tokens/:id`                        -> 2xx
#   game master only (a player gets 404). A creature of another universe or
#   unknown: 404 or 422, nothing created.
#
# Current hit points
# - column `characters.current_hit_points`; `Character#current_hit_points`
#   equals `#max_hit_points` until the first change. Database: CHECK >= 0.
# - `PATCH /parties/:party_id/characters/:id/hit_points`
#   `PATCH /parties/:party_id/creature_tokens/:id/hit_points`
#   body { change: "damage" | "heal", amount: Integer > 0 }, game master only,
#   in or out of combat; amount as an Integer or a string of digits, anything
#   else (0, negative, decimal, text, missing) 422. Answer 200 { "hit_points" => { "current", "max",
#   "state" } }, the value bounded to 0..max, the state computed by the server.
#
# Encounter (one active combat per party at most)
# - model `Combat` (table `combats`): `belongs_to :party`, integer `round`,
#   `ended_at` (nil while active); partial unique index on party_id where
#   ended_at IS NULL. Model `CombatParticipant` (table `combat_participants`):
#   `belongs_to :combat`, `character_id` or `creature_token_id` (exactly one),
#   booleans `action_used`, `bonus_action_used`, `reaction_used`, integer
#   `movement_used`; other columns (initiative, order...) are free. Its id is
#   the participant id of the projections.
# - `GET    /parties/:party_id/combat` -> 200 { "combat" => projection | nil }
#   (GmProjection.combat for the game master, TableProjection.combat(combat,
#   viewer) for a player);
#   `POST   /parties/:party_id/combat` { character_ids: [], creature_token_ids: [] }
#   -> 201 { "combat" => GmProjection.combat }; every participant stands on the
#   map of the party (a character without pawn: 4xx; a record of another
#   party: 404; no combat); refused (422) while a combat is active;
#   `DELETE /parties/:party_id/combat` ends it (ended_at set);
#   `POST   /parties/:party_id/combat/next_turn`;
#   `PATCH  /parties/:party_id/combat/order` { participant_ids: [every id, in
#   the wanted order] }: only participants of a same tie may swap, otherwise
#   422 and nothing changes;
#   `POST   /parties/:party_id/combat/participants` { character_id } or
#   { creature_token_id } -> 201, initiative rolled, inserted in the order
#   (already a participant: 422; a record of another party: 404);
#   `DELETE /parties/:party_id/combat/participants/:id`;
#   game master only for all the above mutations;
#   `PATCH  /parties/:party_id/combat/participants/:id`
#   { action_used, bonus_action_used, reaction_used } (any subset; true/false
#   or "true"/"false", any other value 422):
#   the game master for any participant, a player for the participant of his
#   own character only (another one: 404).
# - order: total desc, then Dexterity desc; a remaining tie is flagged and the
#   game master may reorder it. Round 1, first participant current; next_turn
#   goes to the following one, after the last one back to the first and round
#   + 1. At the start of a participant's turn its action, bonus action,
#   reaction and movement are reset.
#
# Movement during combat (existing PATCH /parties/:party_id/token_positions/:id)
# - while a combat is active, a player moves his pawn only when his character
#   is the current participant, and only while movement used + distance <= 6;
#   otherwise 422, the pawn stays, nothing is broadcast. Accepted moves add
#   their distance to the movement used. The game master has no limit. No
#   combat: unchanged behavior.
#
# Projections (explicit allow-lists, keys strings or symbols)
# - `GmProjection.combat(combat)`: { round, participants: [GM_PARTICIPANT_KEYS] }
#   with hit_points { current, max, state }, actions { action, bonus_action,
#   reaction } (booleans), movement { used, max }, initiative (total) and
#   tied_with (participant ids);
# - `TableProjection.combat(combat, viewer)`: keys from TABLE_COMBAT_KEYS;
#   participants with TABLE_PARTICIPANT_KEYS only, creatures only when their
#   cell is currently visible to the players (PartyVision); `me` only for a
#   viewer whose character takes part (ME_KEYS); viewer nil: no `me`;
# - `TvProjection.initiative(combat)`: { round, participants: [TABLE_PARTICIPANT_KEYS] }
#   (what TvInitiativeBand reads), visible creatures only; nil without active
#   combat. `TvProjection.initial_state(party)` carries it under `initiative`;
# - `GmProjection.creature_tokens(map)`: every token, keys id x y label
#   hit_points; `TableProjection.creature_tokens(map, visible:)` and
#   `TvProjection.creature_tokens(map, visible:)`: tokens on a currently
#   visible cell, keys CREATURE_TOKEN_KEYS only. kind: "player" for a
#   character, "hostile" for a creature.
#
# Every combat mutation answers 2xx; POST /combat answers 201
# { "combat" => GmProjection.combat }. A route without active combat answers
# 404 or 422.
#
# Real time (receive-only channels, no new action method)
# - after every combat mutation: { event: "combat_updated", combat: ... } on
#   "party:<id>:gm" (GmProjection.combat) and "party:<id>:table"
#   (TableProjection.combat(combat, nil)); { event: "combat_updated",
#   initiative: TvProjection.initiative } on the TV screen stream (when a link
#   is usable); combat nil / initiative nil once ended;
# - after a creature token is placed, moved or removed:
#   { event: "creature_tokens_updated", creature_tokens: [...] } on the three
#   streams, each with its own projection; `fog_updated` on the table and the
#   screen also carries `creature_tokens` (visible ones);
# - PartyChannel initial_state carries `combat` and `creature_tokens` (role
#   projection); TvProjection.initial_state carries `initiative` and, when the
#   map is published, `creature_tokens`.
# - no hit point, state, action or movement of anybody ever reaches the table
#   stream or the screen; a creature on a hidden cell is never named there.
module CombatHelpers
  include ActionCable::TestHelper

  TABLE_COMBAT_KEYS = %w[round phase participants me].freeze
  TABLE_PARTICIPANT_KEYS = %w[id name kind current].freeze
  ME_KEYS = %w[participant_id hit_points actions movement].freeze
  GM_PARTICIPANT_KEYS = %w[id name kind initiative current tied_with hit_points actions movement].freeze
  CREATURE_TOKEN_KEYS = %w[id x y label].freeze
  # Keys that never reach the table stream nor the screen, at any depth.
  PRIVATE_KEYS = %w[hp hit_points current_hit_points max_hit_points state actions action_used bonus_action_used
                    reaction_used movement movement_used initiative tied_with email user_id character_id
                    creature_id].freeze

  # Map of the combat scene: 12 x 8, a wall all along column x = 6.
  WIDTH = 12
  HEIGHT = 8
  WALL_X = 6
  ALIA_CELL = [ 1, 1 ].freeze
  BROM_CELL = [ 2, 2 ].freeze
  WOLF_CELL = [ 3, 1 ].freeze
  # Behind the wall, far from every pawn: never visible to the players.
  GHOUL_CELL = [ 9, 4 ].freeze

  def gm_of(party) = create(:user).tap { |user| create(:party_membership, :game_master, party: party, user: user) }
  def player_of(party) = create(:user).tap { |user| create(:party_membership, :player, party: party, user: user) }

  def combat_path(party, suffix = "") = "/parties/#{party.id}/combat#{suffix}"
  def creature_tokens_path(party, id = nil) = [ "/parties/#{party.id}/creature_tokens", id ].compact.join("/")
  def character_hit_points_path(party, character) = "/parties/#{party.id}/characters/#{character.id}/hit_points"
  def creature_hit_points_path(party, token) = "/parties/#{party.id}/creature_tokens/#{token.id}/hit_points"
  def participants_path(party, id = nil) = [ "/parties/#{party.id}/combat/participants", id ].compact.join("/")

  # A published 12 x 8 map with a wall along column WALL_X.
  def combat_map_for(party)
    party.reload.map_state || begin
      cells = Array.new(HEIGHT) { Array.new(WIDTH) { "empty" } }
      cells.each { |row| row[WALL_X] = "wall" }
      create(:map_state, :published, party: party, width: WIDTH, height: HEIGHT, cells: cells, start_points: [])
    end
  end

  # The sheet of +user+ in +party+, named +name+, with its pawn on +cell+.
  # Points: Alia-like (dex 14, con 10) or Brom-like (dex 10, con 12).
  def character_on_map(party, user, name:, cell:, points:)
    character = create(:character, party: party, user: user, name: name, **points)
    create(:token_position, map_state: combat_map_for(party), character: character, x: cell[0], y: cell[1])
    character
  end

  # Dexterity 14 (+2), Constitution 10: 8 max hit points with a d8 job.
  ALIA_POINTS = { strength_points: 2, dexterity_points: 4, constitution_points: 0 }.freeze
  # Dexterity 10 (+0), Constitution 12: 10 max hit points with a d8 job.
  BROM_POINTS = { strength_points: 4, dexterity_points: 0, constitution_points: 2 }.freeze

  def creature_token_on(party, creature, cell)
    create(:creature_token, map_state: combat_map_for(party), creature: creature, x: cell[0], y: cell[1])
  end

  # A full table: game master, Alia (player) and Brom (player) with pawns, a
  # wolf (Dexterity 16, 22 hit points) in sight and a ghoul (Dexterity 10,
  # 18 hit points) behind the wall. Returns a Hash.
  def combat_scene
    party = create(:party, :ready, name: "Les Brumes d'Ys")
    gm = gm_of(party)
    alia_user = player_of(party)
    brom_user = player_of(party)
    map = combat_map_for(party)
    alia = character_on_map(party, alia_user, name: "Alia", cell: ALIA_CELL, points: ALIA_POINTS)
    brom = character_on_map(party, brom_user, name: "Brom", cell: BROM_CELL, points: BROM_POINTS)
    wolf = create(:creature, universe: party.universe, name: "Loup des brumes", dexterity: 16, hit_points: 22)
    ghoul = create(:creature, universe: party.universe, name: "Goule", dexterity: 10, hit_points: 18)
    { party: party, gm: gm, alia_user: alia_user, brom_user: brom_user, map: map, alia: alia, brom: brom,
      wolf: wolf, ghoul: ghoul, wolf_token: creature_token_on(party, wolf, WOLF_CELL),
      ghoul_token: creature_token_on(party, ghoul, GHOUL_CELL) }
  end

  # Every initiative d20 shows +face+, so that the order only depends on the
  # modifiers and the Dexterity scores.
  def fix_initiative_die(face = 10)
    allow(SecureRandom).to receive(:rand).and_call_original
    allow(SecureRandom).to receive(:rand).with(1..20).and_return(face)
  end

  # Signs +account+ in on a fresh integration session (a previous account is
  # signed out).
  def sign_in_through_form(account)
    reset!
    token = csrf_token_from("/users/sign_in")
    post "/users/sign_in", params: { authenticity_token: token,
                                     user: { email: account.email, password: valid_password } }
  end

  # A valid CSRF token of the current session.
  def session_csrf_token(signed_in: true)
    get(signed_in ? "/users/edit" : "/users/sign_in")
    response.body[/name="csrf-token" content="([^"]+)"/, 1]
  end

  # Sends a JSON request as the current session. +token+ nil: a fresh valid
  # CSRF token; :none: no token at all.
  def send_json(verb, path, body = nil, token: nil)
    token = session_csrf_token if token.nil? && verb != :get
    headers = { "CONTENT_TYPE" => "application/json", "ACCEPT" => "application/json" }
    headers["X-CSRF-Token"] = token if token && token != :none
    options = { headers: headers }
    options[:params] = body.to_json unless body.nil?
    send(verb, path, **options)
    response
  end

  # Starts a combat as the signed-in game master and returns its projection.
  def start_combat(party, characters: [], creature_tokens: [])
    send_json(:post, combat_path(party), { character_ids: characters.map(&:id),
                                           creature_token_ids: creature_tokens.map(&:id) })
    response.parsed_body["combat"]
  end

  # Starts a combat of +party+ in a separate integration session signed in as
  # +gm+, so that the session of the example is left untouched (isolation
  # matrix: the path is built before the example signs in). Returns the GM
  # projection of the combat.
  def start_combat_aside(party, gm, creature_tokens: [], characters: [], placement: false)
    aside = open_session
    aside.get "/users/sign_in"
    aside.post "/users/sign_in", params: { authenticity_token: csrf_of(aside),
                                           user: { email: gm.email, password: valid_password } }
    aside.get "/users/edit"
    aside.post combat_path(party), params: { character_ids: characters.map(&:id),
                                             creature_token_ids: creature_tokens.map(&:id),
                                             placement: placement }.to_json,
                                   headers: { "CONTENT_TYPE" => "application/json", "ACCEPT" => "application/json",
                                              "X-CSRF-Token" => csrf_of(aside) }
    raise "the combat could not be started (#{aside.response.status})" unless aside.response.status == 201

    aside.response.parsed_body["combat"]
  end

  def csrf_of(session) = session.response.body[/name="csrf-token" content="([^"]+)"/, 1]

  # The combat as the signed-in account reads it.
  def read_combat(party)
    send_json(:get, combat_path(party))
    response.parsed_body["combat"]
  end

  def participants_of(combat) = combat.fetch("participants")

  def names_in_order(combat) = participants_of(combat).map { |entry| entry["name"] }

  # The participant whose name starts with +prefix+ (a creature is « Loup des brumes 1 »).
  def participant_named(combat, prefix)
    participants_of(combat).find { |entry| entry["name"].to_s.start_with?(prefix) } ||
      raise("no participant named #{prefix.inspect} in #{names_in_order(combat).inspect}")
  end

  def current_name(combat) = participants_of(combat).find { |entry| entry["current"] }&.fetch("name")

  def active_combats(party) = Combat.where(party_id: party.id, ended_at: nil)

  def go_online(party, user) = PartyPresence.register(party_id: party.id, kind: "party", user_id: user.id)

  def usable_tv_link(party)
    TvLink.create!(party: party, secret_digest: TvLink.digest_of(TvLink.generate_secret), expires_at: 6.hours.from_now)
  end

  def gm_stream_of(party) = "party:#{party.id}:gm"
  def table_stream_of(party) = "party:#{party.id}:table"
  def screen_stream_of(party) = TvChannel.screen_stream(party.id)

  def clear_broadcasts = ActionCable.server.pubsub.clear

  def stream_messages(stream) = ActionCable.server.pubsub.broadcasts(stream).map { |raw| JSON.parse(raw) }

  def events(stream, name) = stream_messages(stream).select { |message| message["event"] == name }

  def deep_keys(value)
    case value
    when Hash then value.keys.map(&:to_s) + value.values.flat_map { |item| deep_keys(item) }
    when Array then value.flat_map { |item| deep_keys(item) }
    else []
    end
  end

  # Normalizes a projection (symbol or string keys) to its JSON form.
  def wire(value) = JSON.parse(JSON.generate(value))
end

RSpec.configure { |config| config.include CombatHelpers, combat: true }

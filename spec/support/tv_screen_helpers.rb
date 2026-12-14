# Helpers for the acceptance specs of the TV screen data (header, public map
# and pawns, roll band).
#
# Contract asked of the developer (the ticket leaves the names free, the specs
# need fixed ones). Screens have no account, so what they receive is a
# dedicated allow-list projection, `TvProjection`, never a role of an account.
#
# On subscription of a valid screen, TvChannel transmits (to the subscriber
# alone) one message:
#   { "event" => "initial_state",
#     "party"  => { "name" => String, "mode" => "exploration" },
#     "map"    => TableProjection.map_state(map),             # only when published
#     "tokens" => [ { "id", "x", "y", "label" }, ... ],       # only when published, in sight only
#     "rolls"  => [ <roll event>, ... ] }                     # 10 latest, oldest first
# `map` and `tokens` are ABSENT (no key at all) while no map is published.
# A pawn holds exactly id, x, y and label (the character name); never `mine`.
# The map and the pawns go through the fog of war (spec/support/fog_of_war_helpers.rb).
# A roll event holds keys from ROLL_KEYS only (same shape as DiceRollProjection).
#
# On "tv:party:<id>:screen", after the change is saved (and only while a usable
# link of the party exists), the server broadcasts:
#   { "event" => "dice_rolled", ... ROLL_KEYS }
#   { "event" => "token_moved", "token_id", "x", "y" }        (published map only)
#   { "event" => "map_published", "map" => ..., "tokens" => [ ... ] }
#   { "event" => "map_updated",   "map" => ..., "tokens" => [ ... ] } (published map only)
# Nothing else reaches the screen stream: no start point, no draft map, no
# message of the game master stream.
module TvScreenHelpers
  include ActiveSupport::Testing::TimeHelpers

  ROLL_KEYS = %w[event id mode author author_dice_style composition modifier advantage advantage_sides dice total critical
                 created_at].freeze
  PAWN_KEYS = %w[id x y label].freeze
  # Keys and words that never reach a screen, at any depth.
  FORBIDDEN_KEYS = %w[hp hit_points pv life state status conditions defense defence verdict email user_id account_id
                      character_id mine start_points start_point draft pitch role].freeze

  def screen_stream(party) = TvChannel.screen_stream(party.id)

  def screen_messages(party)
    ActionCable.server.pubsub.broadcasts(screen_stream(party)).map { |raw| JSON.parse(raw) }
  end

  def deep_keys(value)
    case value
    when Hash then value.keys.map(&:to_s) + value.values.flat_map { |item| deep_keys(item) }
    when Array then value.flat_map { |item| deep_keys(item) }
    else []
    end
  end

  def published_map_with_pawns(party, players)
    map = create(:map_state, :published, party: party, width: 5, height: 3, start_points: [ [ 2, 1 ] ])
    pawns = players.each_with_index.map do |user, index|
      character = create(:character, party: party, user: user)
      create(:token_position, map_state: map, character: character, x: index, y: 2)
    end
    [ map, pawns ]
  end

  def sign_in_through_form(account)
    token = csrf_token_from("/users/sign_in")
    post "/users/sign_in", params: { authenticity_token: token,
                                     user: { email: account.email, password: valid_password } }
  end

  def session_csrf_token
    get "/users/edit"
    response.body[/name="csrf-token" content="([^"]+)"/, 1]
  end

  # Sends a JSON request as the signed-in session, with a valid CSRF token.
  def send_json(verb, path, body = nil)
    headers = { "CONTENT_TYPE" => "application/json", "ACCEPT" => "application/json",
                "X-CSRF-Token" => session_csrf_token }
    public_send(verb, path, params: body&.to_json, headers: headers)
  end

  def roll_one_d20
    send_json(:post, "/parties/#{party.id}/dice_rolls",
              { composition: [ { sides: 20, count: 1 } ], modifier: 2, advantage: "none", advantage_sides: nil })
    expect(response).to have_http_status(:created)
  end
end

RSpec.configure { |config| config.include TvScreenHelpers, tv_screen: true }

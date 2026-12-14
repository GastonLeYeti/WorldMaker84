# Helpers for the acceptance specs of the dice roll actions (Trello S2EBNm0Q
# "Lancer de dés en partie : lancer virtuel (résultat serveur) et saisie d'un
# lancer physique, diffusés à la table").
#
# Contract asked of the developer (the ticket leaves the names free, the specs
# need fixed ones, following docs/flux-temps-reel.md flux 3 and
# docs/systeme-de-des.md):
# - two mutations (HTTP, CSRF, Pundit; never the WebSocket), routed under
#   /parties/:party_id, JSON in, JSON out:
#     POST /parties/:party_id/dice_rolls           virtual roll
#       { composition: [{ sides, count }, ...], modifier: <int, default 0>,
#         advantage: "none" | "advantage" | "disadvantage",
#         advantage_sides: <die type of the advantage, present in composition> }
#       mixed compositions are allowed (1d20 + 2d6); ONE die of
#       advantage_sides is thrown twice, the best (advantage) or the worst
#       (disadvantage) is kept, the second throw counts in the cap of 10 dice;
#     POST /parties/:party_id/physical_dice_rolls  physical entry
#       { dice: [{ sides, value }, ...], modifier: <int, default 0> }
#       the composition is derived by the server, the total is sum + modifier;
# - the role is read from PartyMembership; every member of the party (game
#   master or player) may roll; the author is the signed-in user, never a
#   parameter; the party is the one of the URL, never a parameter;
# - the result of a virtual roll comes from the dice engine only. The random
#   source in production is SecureRandom (ADR-06); the specs replace
#   SecureRandom.rand by a scripted source (ScriptedRng), and the faces are
#   drawn in composition order, the second throw of the advantage right after
#   the die of that type. A refused request draws nothing (neither the engine
#   Rules::Dice.roll nor SecureRandom.rand is called);
# - success: 201 and the JSON of the roll, which is also the event broadcast on
#   "party:<id>:gm" AND "party:<id>:table" after the roll is saved:
#   { event: "dice_rolled", id, mode, author, composition, modifier, advantage,
#     advantage_sides, dice, total, critical, created_at }, taken from
#   ROLL_EVENT_KEYS only. `author` is the readable name of the author (his
#   pseudo), never an e-mail address. `critical` is "success" (natural 20 on
#   the kept d20), "failure" (natural 1 on the kept d20) or nil, computed by
#   the server;
# - refusal of the input: 422 { errors: [String, ...] } with French messages
#   of config/locales/fr.yml (never a raw engine message), nothing saved,
#   nothing broadcast.
module DiceRollActionHelpers
  include ActionCable::TestHelper

  ROLL_EVENT_KEYS = %w[event id mode author author_dice_style composition modifier advantage advantage_sides dice total critical
                       created_at].freeze
  REQUIRED_ROLL_EVENT_KEYS = %w[event id mode author author_dice_style composition modifier advantage dice total].freeze

  def roll_path(party) = "/parties/#{party.id}/dice_rolls"
  def physical_roll_path(party) = "/parties/#{party.id}/physical_dice_rolls"
  def gm_stream_of(party) = "party:#{party.id}:gm"
  def table_stream_of(party) = "party:#{party.id}:table"

  def gm_of_party(party) = create(:user).tap { |user| create(:party_membership, :game_master, party: party, user: user) }
  def player_of_party(party) = create(:user).tap { |user| create(:party_membership, :player, party: party, user: user) }

  def sign_in_through_form(account)
    token = csrf_token_from("/users/sign_in")
    post "/users/sign_in", params: { authenticity_token: token,
                                     user: { email: account.email, password: valid_password } }
  end

  # A valid CSRF token of the current session.
  def session_csrf_token(signed_in: true)
    get(signed_in ? "/users/edit" : "/users/sign_in")
    response.body[/name="csrf-token" content="([^"]+)"/, 1]
  end

  # Posts +body+ as the current session. +token+ nil: a fresh valid token;
  # :none: no token. +json+ false: navigational request (no JSON Accept).
  # +clear+ false keeps the broadcasts of the previous request.
  def post_roll(path, body, token: nil, json: true, signed_in: true, clear: true)
    token = session_csrf_token(signed_in: signed_in) if token.nil?
    headers = { "CONTENT_TYPE" => "application/json" }
    headers["ACCEPT"] = "application/json" if json
    headers["X-CSRF-Token"] = token unless token == :none
    clear_broadcasts if clear
    post path, params: body.to_json, headers: headers
  end

  def group(sides, count) = { "sides" => sides, "count" => count }

  def virtual_body(composition: [ group(20, 1) ], modifier: 0, advantage: "none", advantage_sides: nil)
    { composition: composition, modifier: modifier, advantage: advantage, advantage_sides: advantage_sides }
  end

  def physical_body(dice:, modifier: 0)
    { dice: dice.map { |sides, value| { sides: sides, value: value } }, modifier: modifier }
  end

  # Replaces the random source of the application by scripted faces and
  # returns it, so that a spec can read how many dice were drawn.
  def script_dice(*faces)
    ScriptedRng.new(*faces).tap do |rng|
      allow(SecureRandom).to receive(:rand) { |*args| rng.rand(*args) }
    end
  end

  # Forbids any draw: the engine and the random source must stay untouched.
  def expect_no_draw
    expect(Rules::Dice).not_to receive(:roll)
    expect(SecureRandom).not_to receive(:rand)
  end

  def clear_broadcasts = ActionCable.server.pubsub.clear

  # Every message broadcast so far, by stream (test cable adapter).
  def all_broadcasts = (ActionCable.server.pubsub.instance_variable_get(:@channels_data) || {}).select { |_, v| v.any? }

  def roll_events(stream)
    broadcasts(stream).map { |raw| JSON.parse(raw) }.select { |message| message["event"] == "dice_rolled" }
  end

  def json_body = JSON.parse(response.body)

  # A French, translated message: not a missing translation, no raw
  # interpolation, not the English message of the engine.
  def expect_french_error_messages
    errors = json_body["errors"]
    expect(errors).to be_a(Array).and(be_present)
    errors.each do |message|
      expect(message).to be_a(String).and(match(/\p{L}/))
      expect(message).not_to match(/translation missing|%\{|at most \d+ dice|unsupported die/i)
    end
  end
end

RSpec.configure { |config| config.include DiceRollActionHelpers, dice_roll_action: true }

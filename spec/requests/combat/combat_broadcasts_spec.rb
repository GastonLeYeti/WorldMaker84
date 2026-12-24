require "rails_helper"
require "json"

# Acceptance (combat, server side), section 6 "Projections et temps réel":
# mutations go through HTTP, the Action Cable streams only broadcast, each
# audience gets its own allow-listed projection, the values are computed by
# the server. Nothing private (hit points, state, actions, movement) reaches
# the table stream nor the screen; a creature on a hidden cell is never named
# there. Contract: spec/support/combat_helpers.rb.
RSpec.describe "Combat in real time", :combat, type: :request do
  include AccountsHelpers

  around { |example| with_forgery_protection { example.run } }

  let(:scene) { combat_scene }
  let(:party) { scene[:party] }

  before do
    fix_initiative_die
    go_online(party, scene[:alia_user])
    usable_tv_link(party)
    sign_in_through_form(scene[:gm])
  end

  def start_full_combat
    start_combat(party, characters: [ scene[:alia], scene[:brom] ],
                        creature_tokens: [ scene[:wolf_token], scene[:ghoul_token] ])
  end

  def shared_messages = stream_messages(table_stream_of(party)) + stream_messages(screen_stream_of(party))

  # The screen message carries its band under the top-level `initiative` key
  # (contract of the screen); that envelope key is not the private initiative
  # score, so it is unwrapped and its content checked like any other value.
  def shared_payloads
    screen = stream_messages(screen_stream_of(party)).map do |message|
      message.is_a?(Hash) ? [ message.except("initiative"), message["initiative"] ] : message
    end
    stream_messages(table_stream_of(party)) + screen
  end

  def expect_nothing_private_shared
    expect(deep_keys(shared_payloads) & CombatHelpers::PRIVATE_KEYS).to be_empty
    expect(JSON.generate(shared_messages)).not_to include("Goule")
  end

  describe "section 6: the channels stay receive-only" do
    it "exposes no action on the party channel nor on the TV channel" do
      expect(PartyChannel.action_methods.to_a - %w[subscribed unsubscribed]).to be_empty
      expect(TvChannel.action_methods.to_a - %w[subscribed unsubscribed]).to be_empty
    end
  end

  describe "section 6: starting the combat is broadcast to each audience with its own projection" do
    before do
      clear_broadcasts
      start_full_combat
    end

    it "sends the game master the full projection" do
      message = events(gm_stream_of(party), "combat_updated").last

      expect(message["combat"]).to eq(wire(GmProjection.combat(Combat.find_by!(party_id: party.id, ended_at: nil))))
    end

    it "sends the table the order, names only, without `me` and without the hidden ghoul" do
      message = events(table_stream_of(party), "combat_updated").last

      expect(message["combat"].keys - %w[round phase participants]).to be_empty
      expect(participants_of(message["combat"]))
        .to all(satisfy { |entry| (entry.keys - CombatHelpers::TABLE_PARTICIPANT_KEYS).empty? })
      expect(names_in_order(message["combat"])).to include("Alia", "Brom", a_string_starting_with("Loup des brumes"))
      expect_nothing_private_shared
    end

    it "sends the screen the initiative band (round, names, current) only" do
      message = events(screen_stream_of(party), "combat_updated").last

      expect(message.keys).to contain_exactly("event", "initiative")
      expect(message["initiative"]["round"]).to eq(1)
      expect_nothing_private_shared
    end
  end

  describe "section 6: every change of the combat is broadcast, never with private values on the shared streams" do
    before { start_full_combat }

    it "broadcasts the next turn" do
      clear_broadcasts
      send_json(:post, combat_path(party, "/next_turn"))

      expect(current_name(events(table_stream_of(party), "combat_updated").last["combat"])).to eq("Alia")
      expect(events(screen_stream_of(party), "combat_updated").last.dig("initiative", "participants")
               .find { |entry| entry["current"] }["name"]).to eq("Alia")
      expect_nothing_private_shared
    end

    it "keeps the damage of a character off the shared streams" do
      clear_broadcasts
      send_json(:patch, character_hit_points_path(party, scene[:brom]), { change: "damage", amount: 8 })

      expect_nothing_private_shared
      expect(JSON.generate(shared_messages)).not_to include("critical")
    end

    it "keeps the actions of a participant off the shared streams" do
      clear_broadcasts
      id = participant_named(read_combat(party), "Brom")["id"]
      send_json(:patch, participants_path(party, id), { action_used: true })

      expect_nothing_private_shared
    end

    it "broadcasts the end of the combat: no combat for the table, no initiative for the screen" do
      clear_broadcasts
      send_json(:delete, combat_path(party))

      expect(events(gm_stream_of(party), "combat_updated").last["combat"]).to be_nil
      expect(events(table_stream_of(party), "combat_updated").last["combat"]).to be_nil
      expect(events(screen_stream_of(party), "combat_updated").last["initiative"]).to be_nil
    end

    it "broadcasts nothing for a refused mutation" do
      sign_in_through_form(scene[:alia_user])
      clear_broadcasts
      send_json(:post, combat_path(party, "/next_turn"))

      expect(response).to have_http_status(:not_found)
      expect(ActionCable.server.pubsub.instance_variable_get(:@channels_data).to_h.values.flatten).to be_empty
    end
  end

  describe "section 1: placing a creature is broadcast, and a hidden one is never named on the shared streams" do
    before { clear_broadcasts }

    it "tells the game master about an instance placed on a hidden cell, and nobody else" do
      send_json(:post, creature_tokens_path(party), { creature_id: scene[:ghoul].id, x: 10, y: 6 })

      gm_labels = events(gm_stream_of(party), "creature_tokens_updated").last["creature_tokens"].map { |t| t["label"] }
      expect(gm_labels).to include("Goule 2")
      expect(JSON.generate(shared_messages)).not_to include("Goule")
    end

    it "tells the table and the screen about an instance placed on a visible cell, id, cell and label only" do
      send_json(:post, creature_tokens_path(party), { creature_id: scene[:wolf].id, x: 2, y: 0 })

      [ table_stream_of(party), screen_stream_of(party) ].each do |stream|
        tokens = events(stream, "creature_tokens_updated").last["creature_tokens"]
        expect(tokens).to all(satisfy { |token| token.keys.sort == CombatHelpers::CREATURE_TOKEN_KEYS.sort })
        expect(tokens.map { |token| token["label"] }).to include("Loup des brumes 2")
        expect(tokens.map { |token| token["label"] }).not_to include(a_string_starting_with("Goule"))
      end
    end

    it "reveals an instance to the table when a pawn moves into sight of it (fog_updated)" do
      hidden = creature_token_on(party, scene[:ghoul], [ 5, 6 ])
      sign_in_through_form(scene[:alia_user])
      clear_broadcasts
      send_json(:patch, "/parties/#{party.id}/token_positions/#{scene[:alia].token_position.id}", { x: 3, y: 4 })

      expect(response).to have_http_status(:success)
      update = events(table_stream_of(party), "fog_updated").last
      expect(update["creature_tokens"].map { |token| token["id"] }).to include(hidden.id)
    end
  end

  describe "section 6: the initial state of a subscription carries the combat through the projection of the role" do
    include ActionCable::Channel::TestCase::Behavior

    before do
      self.class.tests PartyChannel
      start_full_combat
    end

    def initial_state_of(user)
      stub_connection current_user: user, tv_link: nil
      subscribe(party_id: party.id)
      transmissions.map(&:deep_stringify_keys).find { |message| message["event"] == "initial_state" }
    end

    it "gives the game master the full combat and every creature instance" do
      state = initial_state_of(scene[:gm])

      expect(state["combat"]).to eq(wire(GmProjection.combat(Combat.find_by!(party_id: party.id, ended_at: nil))))
      expect(state["creature_tokens"].map { |token| token["id"] })
        .to contain_exactly(scene[:wolf_token].id, scene[:ghoul_token].id)
    end

    it "gives a player the table combat with his own `me` and the visible creatures only" do
      state = initial_state_of(scene[:alia_user])

      expect(state["combat"].keys - CombatHelpers::TABLE_COMBAT_KEYS).to be_empty
      expect(state.dig("combat", "me", "hit_points")).to eq("current" => 8, "max" => 8, "state" => nil)
      expect(deep_keys(participants_of(state["combat"])) & CombatHelpers::PRIVATE_KEYS).to be_empty
      expect(state["creature_tokens"].map { |token| token["id"] }).to eq([ scene[:wolf_token].id ])
      expect(JSON.generate(state)).not_to include("Goule")
    end
  end
end

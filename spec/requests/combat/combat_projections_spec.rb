require "rails_helper"
require "json"

# Acceptance (combat, server side), sections 1 and 6: what the game master, a
# player and the TV receive of a combat and of the creatures on the map.
# Explicit allow-lists; a creature instance only reaches a player or the TV
# when its cell is visible to the players (same rule as the pawns); never the
# hit points of somebody else. Contract: spec/support/combat_helpers.rb.
#
# Alia is online: the wolf ([3, 1]) is in her sight, the ghoul ([9, 4]) stands
# behind the wall. Order (every d20 shows 10): wolf, Alia, then Brom and the
# ghoul (tied).
RSpec.describe "Combat projections", :combat, type: :request do
  include AccountsHelpers

  around { |example| with_forgery_protection { example.run } }

  let(:scene) { combat_scene }
  let(:party) { scene[:party] }
  let(:map) { scene[:map] }

  before { fix_initiative_die }

  def start_full_combat
    sign_in_through_form(scene[:gm])
    start_combat(party, characters: [ scene[:alia], scene[:brom] ],
                        creature_tokens: [ scene[:wolf_token], scene[:ghoul_token] ])
  end

  def active_combat = Combat.find_by!(party_id: party.id, ended_at: nil)

  def ghoul_id_in(gm_combat) = participant_named(gm_combat, "Goule")["id"]

  describe "section 6: the game master sees everything" do
    it "lists every participant, hidden creature included, with initiative, hit points, state, actions and movement" do
      go_online(party, scene[:alia_user])
      combat = start_full_combat

      expect(participants_of(combat).size).to eq(4)
      expect(participants_of(combat)).to all(satisfy { |entry| (CombatHelpers::GM_PARTICIPANT_KEYS - entry.keys).empty? })
      expect(participant_named(combat, "Alia")["hit_points"]).to eq("current" => 8, "max" => 8, "state" => nil)
      expect(participant_named(combat, "Goule")["hit_points"]).to eq("current" => 18, "max" => 18, "state" => nil)
      expect(participant_named(combat, "Alia")["kind"]).to eq("player")
      expect(participant_named(combat, "Goule")["kind"]).to eq("hostile")
    end

    it "reads the same projection through GmProjection.combat" do
      combat = start_full_combat

      expect(wire(GmProjection.combat(active_combat))).to eq(combat)
    end

    it "lists every creature instance of the map with its hit points (GmProjection.creature_tokens)" do
      tokens = wire(GmProjection.creature_tokens(map))

      expect(tokens.map { |token| token["id"] }).to contain_exactly(scene[:wolf_token].id, scene[:ghoul_token].id)
      ghoul = tokens.find { |token| token["id"] == scene[:ghoul_token].id }
      expect(ghoul).to include("x" => 9, "y" => 4, "label" => scene[:ghoul_token].name)
      expect(ghoul["hit_points"]).to include("current" => 18, "max" => 18)
    end
  end

  describe "section 6: a player sees the order, the current participant, the round, and only his own hit points" do
    before { go_online(party, scene[:alia_user]) }

    def alia_view
      start_full_combat
      sign_in_through_form(scene[:alia_user])
      read_combat(party)
    end

    it "receives only allowed keys (TableProjection.combat)" do
      combat = alia_view

      expect(combat.keys - CombatHelpers::TABLE_COMBAT_KEYS).to be_empty
      expect(combat["round"]).to eq(1)
      expect(participants_of(combat)).to all(satisfy { |entry| (entry.keys - CombatHelpers::TABLE_PARTICIPANT_KEYS).empty? })
    end

    it "receives names in initiative order and the current participant" do
      combat = alia_view

      expect(names_in_order(combat).first(2)).to match([ a_string_starting_with("Loup des brumes"), "Alia" ])
      expect(current_name(combat)).to start_with("Loup des brumes")
    end

    it "never receives the hit points, state, initiative, actions or movement of the participants" do
      combat = alia_view

      expect(deep_keys(participants_of(combat)) & CombatHelpers::PRIVATE_KEYS).to be_empty
    end

    it "receives his own hit points, state, actions and movement under `me`" do
      combat = alia_view

      me = combat.fetch("me")
      expect(me.keys - CombatHelpers::ME_KEYS).to be_empty
      expect(me["participant_id"]).to eq(participant_named(combat, "Alia")["id"])
      expect(me["hit_points"]).to eq("current" => 8, "max" => 8, "state" => nil)
      expect(me["actions"]).to eq("action" => false, "bonus_action" => false, "reaction" => false)
      expect(me["movement"]).to eq("used" => 0, "max" => 6, "remaining" => 6)
    end

    it "never receives the hit points of another character, even after damage" do
      start_full_combat
      send_json(:patch, character_hit_points_path(party, scene[:brom]), { change: "damage", amount: 8 })
      sign_in_through_form(scene[:alia_user])
      body = send_json(:get, combat_path(party)).body

      expect(response.parsed_body.dig("combat", "me", "hit_points", "current")).to eq(8)
      expect(body).not_to include("critical")
      expect(deep_keys(participants_of(response.parsed_body["combat"])) & CombatHelpers::PRIVATE_KEYS).to be_empty
    end

    it "lists a creature only when its cell is visible: the wolf in sight, never the ghoul behind the wall" do
      gm_combat = start_full_combat
      sign_in_through_form(scene[:alia_user])
      body = send_json(:get, combat_path(party)).body
      combat = response.parsed_body["combat"]

      expect(names_in_order(combat)).to include(a_string_starting_with("Loup des brumes"))
      expect(body).not_to include("Goule")
      expect(participants_of(combat).map { |entry| entry["id"] }).not_to include(ghoul_id_in(gm_combat))
    end

    it "lists no creature at all when no player sees its cell" do
      ChannelPresence.delete_all
      start_full_combat
      sign_in_through_form(scene[:brom_user])
      body = send_json(:get, combat_path(party)).body

      expect(body).not_to include("Loup des brumes")
      expect(body).not_to include("Goule")
    end

    it "gives no `me` to a player whose character does not take part" do
      sign_in_through_form(scene[:gm])
      start_combat(party, characters: [ scene[:alia] ], creature_tokens: [ scene[:wolf_token] ])
      sign_in_through_form(scene[:brom_user])

      expect(read_combat(party)["me"]).to be_nil
    end
  end

  describe "section 1: a creature instance reaches a player or the TV only when its cell is visible" do
    before { go_online(party, scene[:alia_user]) }

    it "gives the table the visible instances with id, cell and label only (TableProjection.creature_tokens)" do
      tokens = wire(TableProjection.creature_tokens(map, visible: PartyVision.visible_cells(map)))

      expect(tokens).to eq([ { "id" => scene[:wolf_token].id, "x" => 3, "y" => 1, "label" => scene[:wolf_token].name } ])
    end

    it "gives the TV the same visible instances only (TvProjection.creature_tokens)" do
      tokens = wire(TvProjection.creature_tokens(map, visible: PartyVision.visible_cells(map)))

      expect(tokens).to eq([ { "id" => scene[:wolf_token].id, "x" => 3, "y" => 1, "label" => scene[:wolf_token].name } ])
    end

    it "never names a creature hidden from the players, not even in the TV initial state" do
      start_full_combat
      state = JSON.generate(TvProjection.initial_state(party.reload))

      expect(state).not_to include("Goule")
      expect(state).to include(scene[:wolf_token].name)
    end
  end

  describe "section 6: the TV receives the initiative order, names only (TvProjection, TvInitiativeBand)" do
    before { go_online(party, scene[:alia_user]) }

    it "gives the round and the visible participants with id, name, kind and current only" do
      start_full_combat
      initiative = wire(TvProjection.initiative(active_combat))

      expect(initiative.keys).to contain_exactly("round", "participants")
      expect(initiative["round"]).to eq(1)
      expect(initiative["participants"]).to all(satisfy { |entry| (entry.keys - CombatHelpers::TABLE_PARTICIPANT_KEYS).empty? })
      expect(initiative["participants"].map { |entry| entry["name"] })
        .to match([ a_string_starting_with("Loup des brumes"), "Alia", "Brom" ])
      expect(initiative["participants"].first["current"]).to be(true)
    end

    it "carries neither hit points nor state at any depth" do
      start_full_combat
      initiative = wire(TvProjection.initiative(active_combat))

      expect(deep_keys(initiative) & CombatHelpers::PRIVATE_KEYS).to be_empty
    end

    it "puts the initiative in the initial state of the screen during a combat" do
      start_full_combat
      state = wire(TvProjection.initial_state(party.reload))

      expect(state["initiative"]).to eq(wire(TvProjection.initiative(active_combat)))
    end

    it "has no initiative outside a combat" do
      expect(wire(TvProjection.initial_state(party.reload))["initiative"]).to be_nil
    end
  end
end

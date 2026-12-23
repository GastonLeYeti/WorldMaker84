require "rails_helper"
require "json"

# Acceptance (combat, server side), section 3 "Rencontre": the game master
# starts a combat with characters and creature instances present on the map;
# the server rolls the initiative (d20 + Dexterity modifier, ties broken by
# the highest Dexterity, remaining ties ordered by the game master); round 1
# starts with the first participant; next turn, next round; participants added
# or removed during the combat; end of the combat; one active combat per party.
# Contract: spec/support/combat_helpers.rb.
#
# Every initiative d20 shows 10 (fix_initiative_die): Loup des brumes
# (Dexterity 16) 13, Alia (Dexterity 14) 12, Brom (Dexterity 10) 10 and Goule
# (Dexterity 10) 10, Brom and Goule being tied.
RSpec.describe "Combat encounter", :combat, type: :request do
  include AccountsHelpers

  around { |example| with_forgery_protection { example.run } }

  let(:scene) { combat_scene }
  let(:party) { scene[:party] }
  let(:alia) { scene[:alia] }
  let(:brom) { scene[:brom] }
  let(:wolf_token) { scene[:wolf_token] }
  let(:ghoul_token) { scene[:ghoul_token] }

  before { fix_initiative_die }

  def start_three = start_combat(party, characters: [ alia, brom ], creature_tokens: [ wolf_token ])

  def start_four = start_combat(party, characters: [ alia, brom ], creature_tokens: [ wolf_token, ghoul_token ])

  # Passes the turn as the signed-in game master and returns the combat read afterwards.
  def next_turn
    send_json(:post, combat_path(party, "/next_turn"))
    read_combat(party)
  end

  describe "section 3: the game master starts the combat with participants present on the map" do
    before { sign_in_through_form(scene[:gm]) }

    it "creates one active combat holding exactly the chosen participants" do
      combat = start_three

      expect(response).to have_http_status(:created)
      expect(active_combats(party).count).to eq(1)
      expect(participants_of(combat).size).to eq(3)
      expect(names_in_order(combat)).to include("Alia", "Brom")
      expect(names_in_order(combat)).not_to include(a_string_starting_with("Goule"))
    end

    it "refuses a character without pawn on the map (4xx) and starts nothing" do
      absent = create(:character, party: party, user: player_of(party), name: "Absente")

      start_combat(party, characters: [ alia, absent ])

      expect(response.status).to be_between(400, 499)
      expect(active_combats(party)).to be_empty
    end

    it "refuses a character of another party (404 or 422) and starts nothing" do
      other = combat_scene

      start_combat(party, characters: [ alia, other[:alia] ])

      expect([ 404, 422 ]).to include(response.status)
      expect(active_combats(party)).to be_empty
      expect(active_combats(other[:party])).to be_empty
    end

    it "refuses a creature instance of another party (404 or 422) and starts nothing" do
      other = combat_scene

      start_combat(party, characters: [ alia ], creature_tokens: [ other[:wolf_token] ])

      expect([ 404, 422 ]).to include(response.status)
      expect(active_combats(party)).to be_empty
    end

    it "refuses a combat without participant (422)" do
      start_combat(party)

      expect(response).to have_http_status(:unprocessable_content)
      expect(active_combats(party)).to be_empty
    end

    it "refuses a request without a valid CSRF token and starts nothing" do
      send_json(:post, combat_path(party), { character_ids: [ alia.id ] }, token: :none)

      expect(response).not_to have_http_status(:success)
      expect(active_combats(party)).to be_empty
    end
  end

  describe "section 3: the server rolls the initiative, d20 + Dexterity modifier" do
    before { sign_in_through_form(scene[:gm]) }

    it "orders the participants by decreasing total" do
      combat = start_three

      expect(names_in_order(combat)).to match([ a_string_starting_with("Loup des brumes"), "Alia", "Brom" ])
    end

    it "gives each participant d20 + its Dexterity modifier" do
      combat = start_three

      totals = participants_of(combat).to_h { |entry| [ entry["name"].sub(/ \d+\z/, ""), entry["initiative"] ] }
      expect(totals).to eq("Loup des brumes" => 13, "Alia" => 12, "Brom" => 10)
    end

    it "rolls the d20 on the server, one per participant" do
      start_three

      expect(SecureRandom).to have_received(:rand).with(1..20).exactly(3).times
    end

    it "breaks an equal total by the highest Dexterity (Dexterity 15 before 14, both +2)" do
      spectre = create(:creature, universe: party.universe, name: "Spectre", dexterity: 15)
      token = creature_token_on(party, spectre, [ 4, 1 ])

      combat = start_combat(party, characters: [ alia ], creature_tokens: [ token ])

      expect(names_in_order(combat)).to match([ a_string_starting_with("Spectre"), "Alia" ])
      expect(participants_of(combat).map { |entry| entry["tied_with"] }).to all(be_empty)
    end

    it "flags participants with the same total and the same Dexterity as tied" do
      combat = start_four
      brom_entry = participant_named(combat, "Brom")
      ghoul_entry = participant_named(combat, "Goule")

      expect(brom_entry["tied_with"]).to eq([ ghoul_entry["id"] ])
      expect(ghoul_entry["tied_with"]).to eq([ brom_entry["id"] ])
      expect(participant_named(combat, "Alia")["tied_with"]).to eq([])
    end
  end

  describe "section 3: the game master may reorder tied participants only" do
    before { sign_in_through_form(scene[:gm]) }

    it "swaps two tied participants" do
      combat = start_four
      ids = participants_of(combat).map { |entry| entry["id"] }
      swapped = ids[0, 2] + ids[2, 2].reverse

      send_json(:patch, combat_path(party, "/order"), { participant_ids: swapped })

      expect(response).to have_http_status(:success)
      expect(participants_of(read_combat(party)).map { |entry| entry["id"] }).to eq(swapped)
    end

    it "refuses to swap participants that are not tied (422) and keeps the order" do
      combat = start_four
      ids = participants_of(combat).map { |entry| entry["id"] }

      send_json(:patch, combat_path(party, "/order"), { participant_ids: [ ids[1], ids[0], ids[2], ids[3] ] })

      expect(response).to have_http_status(:unprocessable_content)
      expect(participants_of(read_combat(party)).map { |entry| entry["id"] }).to eq(ids)
    end

    it "refuses an order that drops or invents a participant (422)" do
      combat = start_four
      ids = participants_of(combat).map { |entry| entry["id"] }

      send_json(:patch, combat_path(party, "/order"), { participant_ids: ids[0, 3] + [ ids.max + 1000 ] })

      expect(response).to have_http_status(:unprocessable_content)
      expect(participants_of(read_combat(party)).map { |entry| entry["id"] }).to eq(ids)
    end

    it "refuses a player (404)" do
      ids = participants_of(start_four).map { |entry| entry["id"] }
      sign_in_through_form(scene[:alia_user])

      send_json(:patch, combat_path(party, "/order"), { participant_ids: ids[0, 2] + ids[2, 2].reverse })

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "section 3: the combat starts at round 1 with the first participant, then turn by turn" do
    before { sign_in_through_form(scene[:gm]) }

    it "starts at round 1 with the first participant as current" do
      combat = start_three

      expect(combat["round"]).to eq(1)
      expect(current_name(combat)).to start_with("Loup des brumes")
      expect(participants_of(combat).count { |entry| entry["current"] }).to eq(1)
    end

    it "passes to the following participant, round unchanged" do
      start_three
      combat = next_turn

      expect(current_name(combat)).to eq("Alia")
      expect(combat["round"]).to eq(1)
    end

    it "after the last participant, comes back to the first one and increases the round" do
      start_three
      2.times { next_turn }
      combat = next_turn

      expect(current_name(combat)).to start_with("Loup des brumes")
      expect(combat["round"]).to eq(2)
    end

    it "refuses next turn to a player (404) and keeps the current participant" do
      start_three
      sign_in_through_form(scene[:alia_user])
      send_json(:post, combat_path(party, "/next_turn"))

      expect(response).to have_http_status(:not_found)
      sign_in_through_form(scene[:gm])
      expect(current_name(read_combat(party))).to start_with("Loup des brumes")
    end
  end

  describe "section 3: the game master adds or removes a participant during the combat" do
    before { sign_in_through_form(scene[:gm]) }

    let(:shadow_token) do
      shadow = create(:creature, universe: party.universe, name: "Ombre", dexterity: 12)
      creature_token_on(party, shadow, [ 4, 2 ])
    end

    it "rolls the initiative of an added participant and inserts it in the order" do
      start_three
      next_turn
      send_json(:post, participants_path(party), { creature_token_id: shadow_token.id })

      expect(response).to have_http_status(:created)
      combat = read_combat(party)
      expect(names_in_order(combat)).to match([ a_string_starting_with("Loup des brumes"), "Alia",
                                                a_string_starting_with("Ombre"), "Brom" ])
      expect(participant_named(combat, "Ombre")["initiative"]).to eq(11)
    end

    it "keeps the current participant and the round when a participant is added" do
      start_three
      next_turn
      send_json(:post, participants_path(party), { creature_token_id: shadow_token.id })

      combat = read_combat(party)
      expect(current_name(combat)).to eq("Alia")
      expect(combat["round"]).to eq(1)
      expect(current_name(next_turn)).to start_with("Ombre")
    end

    it "adds a character present on the map" do
      start_combat(party, characters: [ alia ], creature_tokens: [ wolf_token ])
      send_json(:post, participants_path(party), { character_id: brom.id })

      expect(response).to have_http_status(:created)
      expect(names_in_order(read_combat(party))).to include("Brom")
    end

    it "refuses to add a participant already in the combat (422)" do
      start_three
      send_json(:post, participants_path(party), { character_id: alia.id })

      expect(response).to have_http_status(:unprocessable_content)
      expect(participants_of(read_combat(party)).size).to eq(3)
    end

    it "removes a participant, who is then skipped" do
      combat = start_three
      next_turn
      send_json(:delete, participants_path(party, participant_named(combat, "Brom")["id"]))

      expect(response).to have_http_status(:success)
      expect(names_in_order(read_combat(party))).not_to include("Brom")
      combat = next_turn
      expect(current_name(combat)).to start_with("Loup des brumes")
      expect(combat["round"]).to eq(2)
    end

    it "refuses a player adding a participant (404)" do
      start_three
      sign_in_through_form(scene[:alia_user])
      send_json(:post, participants_path(party), { creature_token_id: shadow_token.id })

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "section 3: the game master ends the combat" do
    before { sign_in_through_form(scene[:gm]) }

    it "leaves no active combat and the party reads no combat" do
      start_three
      send_json(:delete, combat_path(party))

      expect(response).to have_http_status(:success)
      expect(active_combats(party)).to be_empty
      expect(Combat.where(party_id: party.id).where.not(ended_at: nil).count).to eq(1)
      expect(read_combat(party)).to be_nil
    end

    it "allows a new combat once the previous one is over" do
      start_three
      send_json(:delete, combat_path(party))
      start_three

      expect(response).to have_http_status(:created)
      expect(active_combats(party).count).to eq(1)
    end

    it "refuses a player ending the combat (404), the combat goes on" do
      start_three
      sign_in_through_form(scene[:brom_user])
      send_json(:delete, combat_path(party))

      expect(response).to have_http_status(:not_found)
      expect(active_combats(party).count).to eq(1)
    end
  end

  describe "section 3: at most one active combat per party" do
    before { sign_in_through_form(scene[:gm]) }

    it "refuses a second combat while one is active (422)" do
      start_three
      start_combat(party, characters: [ alia ], creature_tokens: [ ghoul_token ])

      expect(response).to have_http_status(:unprocessable_content)
      expect(active_combats(party).count).to eq(1)
    end

    it "is guaranteed by the database: a second active combat inserted directly is refused" do
      start_three
      row = active_combats(party).first.attributes.except("id")

      expect do
        Combat.transaction(requires_new: true) { Combat.insert!(row) }
      end.to raise_error(ActiveRecord::RecordNotUnique)
      expect(active_combats(party).count).to eq(1)
    end

    it "lets two parties fight at the same time" do
      other = combat_scene
      start_three
      sign_in_through_form(other[:gm])
      start_combat(other[:party], characters: [ other[:alia] ])

      expect(response).to have_http_status(:created)
    end

    it "answers no combat (nil) before any combat" do
      expect(read_combat(party)).to be_nil
      expect(response).to have_http_status(:ok)
    end
  end

  context "with the isolation matrix" do
    # The matrix settings (request_format, allowed_roles) go inside each
    # it_behaves_like block: the shared group defines their defaults and would
    # mask a let declared here.

    def token_in(target_party)
      @tokens ||= {}
      @tokens[target_party.id] ||= creature_token_on(target_party, create(:creature, universe: target_party.universe),
                                                     [ 0, 0 ])
    end

    def gm_of_matrix(target_party) = target_party == other_party ? other_table_game_master : game_master

    # Starts the combat of +target_party+ once, aside, and returns its GM projection.
    def combat_in(target_party)
      @combats ||= {}
      @combats[target_party.id] ||= start_combat_aside(target_party, gm_of_matrix(target_party),
                                                       creature_tokens: [ token_in(target_party) ])
    end

    describe "GET /parties/:party_id/combat" do
      it_behaves_like "une ressource cloisonnée à la partie" do
        let(:request_format) { :json }
        let(:request_verb) { :get }
        let(:path_for_party) { ->(target_party) { combat_in(target_party) && combat_path(target_party) } }
      end
    end

    describe "POST /parties/:party_id/combat" do
      it_behaves_like "une ressource cloisonnée à la partie" do
        let(:request_format) { :json }
        let(:request_verb) { :post }
        let(:allowed_roles) { :gm_only }
        let(:unchanged_data) { -> { Combat.count } }
        let(:path_for_party) do
          ->(target_party) { "#{combat_path(target_party)}?creature_token_ids[]=#{token_in(target_party).id}" }
        end
        let(:other_party_resource_path) do
          ->(target_party, foreign) { "#{combat_path(target_party)}?creature_token_ids[]=#{token_in(foreign).id}" }
        end
      end
    end

    describe "DELETE /parties/:party_id/combat" do
      it_behaves_like "une ressource cloisonnée à la partie" do
        let(:request_format) { :json }
        let(:request_verb) { :delete }
        let(:allowed_roles) { :gm_only }
        let(:unchanged_data) { -> { Combat.where(ended_at: nil).count } }
        let(:path_for_party) { ->(target_party) { combat_in(target_party) && combat_path(target_party) } }
      end
    end

    describe "POST /parties/:party_id/combat/next_turn" do
      it_behaves_like "une ressource cloisonnée à la partie" do
        let(:request_format) { :json }
        let(:request_verb) { :post }
        let(:allowed_roles) { :gm_only }
        let(:unchanged_data) { -> { Combat.order(:id).pluck(:round) } }
        let(:path_for_party) { ->(target_party) { combat_in(target_party) && combat_path(target_party, "/next_turn") } }
      end
    end

    describe "POST /parties/:party_id/combat/participants" do
      it_behaves_like "une ressource cloisonnée à la partie" do
        let(:request_format) { :json }
        let(:request_verb) { :post }
        let(:allowed_roles) { :gm_only }
        let(:unchanged_data) { -> { CombatParticipant.count } }
        let(:path_for_party) do
          lambda do |target_party|
            combat_in(target_party)
            added = creature_token_on(target_party, create(:creature, universe: target_party.universe), [ 1, 0 ])
            "#{participants_path(target_party)}?creature_token_id=#{added.id}"
          end
        end
        let(:other_party_resource_path) do
          lambda do |target_party, foreign|
            combat_in(target_party)
            added = creature_token_on(foreign, create(:creature, universe: foreign.universe), [ 1, 0 ])
            "#{participants_path(target_party)}?creature_token_id=#{added.id}"
          end
        end
      end
    end

    describe "DELETE /parties/:party_id/combat/participants/:id" do
      it_behaves_like "une ressource cloisonnée à la partie" do
        let(:request_format) { :json }
        let(:request_verb) { :delete }
        let(:allowed_roles) { :gm_only }
        let(:unchanged_data) { -> { CombatParticipant.order(:id).pluck(:id) } }
        let(:path_for_party) do
          ->(target_party) { participants_path(target_party, participants_of(combat_in(target_party)).first["id"]) }
        end
        let(:other_party_resource_path) do
          lambda do |target_party, foreign|
            combat_in(target_party)
            participants_path(target_party, participants_of(combat_in(foreign)).first["id"])
          end
        end
      end
    end
  end
end

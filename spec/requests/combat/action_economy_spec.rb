require "rails_helper"
require "json"

# Acceptance (combat, server side), section 4 "Économie d'actions": for each
# participant, action, bonus action and reaction used or not; all three reset
# at the start of its turn; a player checks or unchecks for his own character
# only, the game master for everybody. Contract: spec/support/combat_helpers.rb.
#
# Order (every initiative d20 shows 10): Loup des brumes, Alia, Brom.
RSpec.describe "Combat action economy", :combat, type: :request do
  include AccountsHelpers

  around { |example| with_forgery_protection { example.run } }

  let(:scene) { combat_scene }
  let(:party) { scene[:party] }

  before do
    fix_initiative_die
    sign_in_through_form(scene[:gm])
    @combat = start_combat(party, characters: [ scene[:alia], scene[:brom] ], creature_tokens: [ scene[:wolf_token] ])
  end

  def id_of(name) = participant_named(@combat, name)["id"]

  def mark(name, flags) = send_json(:patch, participants_path(party, id_of(name)), flags)

  def actions_of(name)
    sign_in_through_form(scene[:gm])
    participant_named(read_combat(party), name)["actions"]
  end

  def next_turn = send_json(:post, combat_path(party, "/next_turn"))

  def none_used = { "action" => false, "bonus_action" => false, "reaction" => false }

  def all_used = { "action" => true, "bonus_action" => true, "reaction" => true }

  describe "section 4: action, bonus action and reaction used or not, per participant" do
    it "starts with nothing used" do
      expect(participant_named(@combat, "Alia")["actions"]).to eq(none_used)
    end

    it "lets the game master check each of the three for any participant" do
      mark("Loup des brumes", { action_used: true, bonus_action_used: true, reaction_used: true })

      expect(response).to have_http_status(:success)
      expect(actions_of("Loup des brumes")).to eq(all_used)
    end

    it "keeps the three independent" do
      mark("Brom", { bonus_action_used: true })

      expect(actions_of("Brom")).to eq(none_used.merge("bonus_action" => true))
    end

    it "refuses a value that is not a boolean (422) and changes nothing" do
      mark("Brom", { action_used: "maybe" })

      expect(response).to have_http_status(:unprocessable_content)
      expect(actions_of("Brom")).to eq(none_used)
    end
  end

  describe "section 4: a player checks or unchecks for his own character only" do
    it "lets the player check the action of his own character" do
      sign_in_through_form(scene[:alia_user])
      mark("Alia", { action_used: true })

      expect(response).to have_http_status(:success)
      expect(actions_of("Alia")).to eq(none_used.merge("action" => true))
    end

    it "lets the player uncheck it" do
      sign_in_through_form(scene[:alia_user])
      mark("Alia", { reaction_used: true })
      mark("Alia", { reaction_used: false })

      expect(actions_of("Alia")).to eq(none_used)
    end

    it "shows the player his own actions" do
      sign_in_through_form(scene[:alia_user])
      mark("Alia", { bonus_action_used: true })

      expect(read_combat(party).dig("me", "actions")).to eq(none_used.merge("bonus_action" => true))
    end

    it "refuses the player checking for another character (404), nothing changes" do
      sign_in_through_form(scene[:alia_user])
      mark("Brom", { action_used: true })

      expect(response).to have_http_status(:not_found)
      expect(actions_of("Brom")).to eq(none_used)
    end

    it "refuses the player checking for a creature (404), nothing changes" do
      sign_in_through_form(scene[:alia_user])
      mark("Loup des brumes", { reaction_used: true })

      expect(response).to have_http_status(:not_found)
      expect(actions_of("Loup des brumes")).to eq(none_used)
    end

    it "ignores a forged owner or role in the request" do
      sign_in_through_form(scene[:alia_user])
      mark("Brom", { action_used: true, user_id: scene[:brom_user].id, role: "gm" })

      expect(response).to have_http_status(:not_found)
      expect(actions_of("Brom")).to eq(none_used)
    end
  end

  describe "section 4: the three are reset at the start of the participant's turn" do
    it "resets action, bonus action and reaction of the participant whose turn begins" do
      mark("Alia", { action_used: true, bonus_action_used: true, reaction_used: true })
      next_turn

      expect(actions_of("Alia")).to eq(none_used)
    end

    it "does not reset the other participants" do
      mark("Brom", { action_used: true, reaction_used: true })
      next_turn

      expect(actions_of("Brom")).to eq(none_used.merge("action" => true, "reaction" => true))
    end

    it "resets the first participant when a new round begins" do
      mark("Loup des brumes", { action_used: true })
      3.times { next_turn }

      expect(actions_of("Loup des brumes")).to eq(none_used)
    end
  end
end

RSpec.describe "Combat action economy, isolation", :combat, type: :request do
  include AccountsHelpers

  around { |example| with_forgery_protection { example.run } }

  before { fix_initiative_die }

  context "with the isolation matrix" do
    # The matrix settings (request_format, allowed_roles) go inside each
    # it_behaves_like block: the shared group defines their defaults and would
    # mask a let declared here.

    # The participant of the sheet of +owner+ in the combat of +target_party+,
    # started aside by +gm+.
    def own_participant_in(target_party, owner, gm)
      @participants ||= {}
      @participants[target_party.id] ||= begin
        sheet = character_on_map(target_party, owner, name: "Sheet #{target_party.id}", cell: [ 0, 0 ], points: CombatHelpers::ALIA_POINTS)
        participants_of(start_combat_aside(target_party, gm, characters: [ sheet ])).first["id"]
      end
    end

    describe "PATCH /parties/:party_id/combat/participants/:id" do
      it_behaves_like "une ressource cloisonnée à la partie" do
        let(:request_format) { :json }
        let(:request_verb) { :patch }
        let(:unchanged_data) { -> { CombatParticipant.order(:id).pluck(:id, :action_used) } }
        let(:path_for_party) do
          lambda do |target_party|
            id = own_participant_in(target_party, player, game_master)
            "#{participants_path(target_party, id)}?action_used=true"
          end
        end
        let(:other_party_resource_path) do
          lambda do |target_party, foreign|
            id = own_participant_in(foreign, other_table_player, other_table_game_master)
            "#{participants_path(target_party, id)}?action_used=true"
          end
        end
      end
    end
  end
end

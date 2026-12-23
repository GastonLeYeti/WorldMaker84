require "rails_helper"
require "json"

# Acceptance (combat, server side), section 2 "PV courants des personnages":
# current hit points are stored and default to the maximum; the game master
# applies damage or healing to a character or a creature instance; the value
# stays between 0 and the maximum and the state is computed by the server.
# Contract: spec/support/combat_helpers.rb.
RSpec.describe "Current hit points", :combat, type: :request do
  include AccountsHelpers

  around { |example| with_forgery_protection { example.run } }

  let(:scene) { combat_scene }
  let(:party) { scene[:party] }
  let(:alia) { scene[:alia] }
  let(:wolf_token) { scene[:wolf_token] }

  def change_character(character, change, amount)
    send_json(:patch, character_hit_points_path(party, character), { change: change, amount: amount })
  end

  def change_creature(token, change, amount)
    send_json(:patch, creature_hit_points_path(party, token), { change: change, amount: amount })
  end

  describe "section 2: current hit points are stored and default to the maximum" do
    it "gives a fresh character its maximum (8 for Alia)" do
      expect(alia.max_hit_points).to eq(8)
      expect(alia.reload.current_hit_points).to eq(8)
    end

    it "stores the current hit points in the characters table" do
      expect(Character.column_names).to include("current_hit_points")
    end
  end

  describe "section 2: the game master applies damage or healing to a character" do
    before { sign_in_through_form(scene[:gm]) }

    it "lowers the current hit points by the damage and answers the new value, the maximum and the state" do
      change_character(alia, "damage", 3)

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body["hit_points"]).to eq("current" => 5, "max" => 8, "state" => nil)
      expect(alia.reload.current_hit_points).to eq(5)
    end

    it "never lowers the hit points below 0, and the character is then down" do
      change_character(alia, "damage", 50)

      expect(response.parsed_body["hit_points"]).to eq("current" => 0, "max" => 8, "state" => "down")
      expect(alia.reload.current_hit_points).to eq(0)
    end

    it "never raises the hit points above the maximum" do
      change_character(alia, "damage", 2)
      change_character(alia, "heal", 40)

      expect(response.parsed_body["hit_points"]).to include("current" => 8, "max" => 8)
      expect(alia.reload.current_hit_points).to eq(8)
    end

    it "computes Wounded at 50 % of the maximum or less" do
      change_character(alia, "damage", 4)

      expect(response.parsed_body.dig("hit_points", "state")).to eq("wounded")
    end

    it "computes Critical at 25 % of the maximum or less" do
      change_character(alia, "damage", 6)

      expect(response.parsed_body.dig("hit_points", "state")).to eq("critical")
    end

    it "works outside any combat" do
      expect(Combat.where(party_id: party.id)).to be_empty
      change_character(alia, "damage", 1)

      expect(response).to have_http_status(:ok)
    end

    [ 0, -3, "abc", 1.5, nil ].each do |amount|
      it "refuses the amount #{amount.inspect} (422) and changes nothing" do
        change_character(alia, "damage", amount)

        expect(response).to have_http_status(:unprocessable_content)
        expect(alia.reload.current_hit_points).to eq(8)
      end
    end

    it "refuses an unknown kind of change (422) and changes nothing" do
      change_character(alia, "set", 1)

      expect(response).to have_http_status(:unprocessable_content)
      expect(alia.reload.current_hit_points).to eq(8)
    end

    it "ignores a forged current value: only the change is read" do
      send_json(:patch, character_hit_points_path(party, alia), { change: "damage", amount: 1, current_hit_points: 99 })

      expect(alia.reload.current_hit_points).to eq(7)
    end
  end

  describe "section 2: the game master applies damage or healing to a creature instance" do
    before { sign_in_through_form(scene[:gm]) }

    it "lowers the current hit points of that instance only" do
      second = creature_token_on(party, scene[:wolf], [ 4, 5 ])
      change_creature(wolf_token, "damage", 12)

      expect(response.parsed_body["hit_points"]).to eq("current" => 10, "max" => 22, "state" => "wounded")
      expect(wolf_token.reload.current_hit_points).to eq(10)
      expect(second.reload.current_hit_points).to eq(22)
    end

    it "bounds the instance between 0 and the hit points of the creature" do
      change_creature(wolf_token, "damage", 100)
      expect(wolf_token.reload.current_hit_points).to eq(0)

      change_creature(wolf_token, "heal", 100)
      expect(wolf_token.reload.current_hit_points).to eq(22)
    end

    it "never changes the creature of the bestiary" do
      change_creature(wolf_token, "damage", 5)

      expect(scene[:wolf].reload.hit_points).to eq(22)
    end
  end

  describe "section 2: a player cannot change hit points, not even his own (404, nothing changes)" do
    before { sign_in_through_form(scene[:alia_user]) }

    it "refuses healing his own character" do
      alia.update_columns(current_hit_points: 3)
      change_character(alia, "heal", 5)

      expect(response).to have_http_status(:not_found)
      expect(alia.reload.current_hit_points).to eq(3)
    end

    it "refuses damaging another character" do
      change_character(scene[:brom], "damage", 5)

      expect(response).to have_http_status(:not_found)
      expect(scene[:brom].reload.current_hit_points).to eq(10)
    end

    it "refuses damaging a creature" do
      change_creature(wolf_token, "damage", 5)

      expect(response).to have_http_status(:not_found)
      expect(wolf_token.reload.current_hit_points).to eq(22)
    end
  end

  describe "section 2: the database keeps the hit points at 0 or more" do
    it "refuses a negative value written around the model (CHECK constraint)" do
      expect do
        Character.transaction(requires_new: true) { alia.update_columns(current_hit_points: -1) }
      end.to raise_error(ActiveRecord::StatementInvalid, /check constraint/i)
    end

    it "refuses a negative value on a creature instance (CHECK constraint)" do
      expect do
        CreatureToken.transaction(requires_new: true) { wolf_token.update_columns(current_hit_points: -1) }
      end.to raise_error(ActiveRecord::StatementInvalid, /check constraint/i)
    end
  end

  context "with the isolation matrix" do
    # The matrix settings (request_format, allowed_roles) go inside each
    # it_behaves_like block: the shared group defines their defaults and would
    # mask a let declared here.

    def sheet_of(target_party)
      @sheets ||= {}
      @sheets[target_party.id] ||= begin
        owner = create(:user).tap { |user| create(:party_membership, :player, party: target_party, user: user) }
        create(:character, party: target_party, user: owner)
      end
    end

    def creature_of(target_party)
      @creature_tokens ||= {}
      @creature_tokens[target_party.id] ||= creature_token_on(target_party, create(:creature, universe: target_party.universe), [ 0, 0 ])
    end

    describe "PATCH /parties/:party_id/characters/:id/hit_points" do
      it_behaves_like "une ressource cloisonnée à la partie" do
        let(:request_format) { :json }
        let(:allowed_roles) { :gm_only }
        let(:request_verb) { :patch }
        let(:unchanged_data) { -> { Character.order(:id).map(&:current_hit_points) } }
        let(:path_for_party) do
          ->(target_party) { "#{character_hit_points_path(target_party, sheet_of(target_party))}?change=damage&amount=1" }
        end
        let(:other_party_resource_path) do
          ->(target_party, foreign) { "#{character_hit_points_path(target_party, sheet_of(foreign))}?change=damage&amount=1" }
        end
      end
    end

    describe "PATCH /parties/:party_id/creature_tokens/:id/hit_points" do
      it_behaves_like "une ressource cloisonnée à la partie" do
        let(:request_format) { :json }
        let(:allowed_roles) { :gm_only }
        let(:request_verb) { :patch }
        let(:unchanged_data) { -> { CreatureToken.order(:id).pluck(:current_hit_points) } }
        let(:path_for_party) do
          ->(target_party) { "#{creature_hit_points_path(target_party, creature_of(target_party))}?change=damage&amount=1" }
        end
        let(:other_party_resource_path) do
          ->(target_party, foreign) { "#{creature_hit_points_path(target_party, creature_of(foreign))}?change=damage&amount=1" }
        end
      end
    end
  end
end

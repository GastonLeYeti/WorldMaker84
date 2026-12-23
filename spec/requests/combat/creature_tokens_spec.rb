require "rails_helper"
require "json"

# Acceptance (combat, server side), section 1 "Créatures sur la carte": the
# game master places a creature of the bestiary of the party's universe on a
# free cell of the map, moves it and removes it; each instance has its own
# current hit points and a number. Contract: spec/support/combat_helpers.rb.
RSpec.describe "Creatures on the map", :combat, type: :request do
  include AccountsHelpers

  around { |example| with_forgery_protection { example.run } }

  let(:scene) { combat_scene }
  let(:party) { scene[:party] }

  def place(creature, x, y) = send_json(:post, creature_tokens_path(party), { creature_id: creature.id, x: x, y: y })

  describe "section 1: the game master places a creature of the party's universe on a free cell" do
    before { sign_in_through_form(scene[:gm]) }

    it "creates the instance on the requested cell" do
      expect { place(scene[:wolf], 4, 5) }.to change(CreatureToken, :count).by(1)
      expect(response).to have_http_status(:created)
      token = CreatureToken.order(:id).last
      expect([ token.x, token.y, token.creature_id, token.map_state_id ]).to eq([ 4, 5, scene[:wolf].id, scene[:map].id ])
    end

    it "initialises the current hit points of the instance to the hit points of the creature" do
      place(scene[:wolf], 4, 5)

      token = CreatureToken.order(:id).last
      expect(token.current_hit_points).to eq(22)
      expect(token.max_hit_points).to eq(22)
    end

    it "numbers a second instance of the same creature (« Loup des brumes 2 »)" do
      place(scene[:wolf], 4, 5)

      second = CreatureToken.order(:id).last
      expect(second.name).to eq("Loup des brumes 2")
      expect(scene[:wolf_token].reload.name).not_to eq(second.name)
    end

    it "refuses a wall (422) and creates nothing" do
      expect { place(scene[:wolf], CombatHelpers::WALL_X, 0) }.not_to change(CreatureToken, :count)
      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body["errors"]).to be_an(Array).and(be_present)
    end

    it "refuses a cell outside the grid (422) and creates nothing" do
      expect { place(scene[:wolf], CombatHelpers::WIDTH, 0) }.not_to change(CreatureToken, :count)
      expect(response).to have_http_status(:unprocessable_content)
    end

    it "refuses a cell holding a pawn (422) and creates nothing" do
      expect { place(scene[:wolf], *CombatHelpers::ALIA_CELL) }.not_to change(CreatureToken, :count)
      expect(response).to have_http_status(:unprocessable_content)
    end

    it "refuses a cell holding another creature (422) and creates nothing" do
      expect { place(scene[:ghoul], *CombatHelpers::WOLF_CELL) }.not_to change(CreatureToken, :count)
      expect(response).to have_http_status(:unprocessable_content)
    end

    it "refuses a creature of another universe, even sent by its id (404 or 422), and creates nothing" do
      foreign = create(:creature, name: "Kraken d'ailleurs")

      expect { place(foreign, 4, 5) }.not_to change(CreatureToken, :count)
      expect([ 404, 422 ]).to include(response.status)
    end

    it "refuses a request without a valid CSRF token and creates nothing" do
      expect do
        send_json(:post, creature_tokens_path(party), { creature_id: scene[:wolf].id, x: 4, y: 5 }, token: :none)
      end.not_to change(CreatureToken, :count)
      expect(response).not_to have_http_status(:success)
    end
  end

  describe "section 1: the game master moves and removes an instance" do
    before { sign_in_through_form(scene[:gm]) }

    it "moves the instance to a free cell" do
      send_json(:patch, creature_tokens_path(party, scene[:wolf_token].id), { x: 4, y: 3 })

      expect(response).to have_http_status(:success)
      expect(scene[:wolf_token].reload.then { |token| [ token.x, token.y ] }).to eq([ 4, 3 ])
    end

    it "refuses to move the instance onto a pawn (422) and keeps it on its cell" do
      send_json(:patch, creature_tokens_path(party, scene[:wolf_token].id), { x: 2, y: 2 })

      expect(response).to have_http_status(:unprocessable_content)
      expect(scene[:wolf_token].reload.then { |token| [ token.x, token.y ] }).to eq(CombatHelpers::WOLF_CELL)
    end

    it "removes the instance from the map" do
      send_json(:delete, creature_tokens_path(party, scene[:wolf_token].id))

      expect(response).to have_http_status(:success)
      expect(CreatureToken.exists?(scene[:wolf_token].id)).to be(false)
    end
  end

  describe "section 1: a player can neither place, move nor remove a creature (404, nothing changes)" do
    before { sign_in_through_form(scene[:alia_user]) }

    it "refuses the placement" do
      expect { place(scene[:wolf], 4, 5) }.not_to change(CreatureToken, :count)
      expect(response).to have_http_status(:not_found)
    end

    it "refuses the move" do
      send_json(:patch, creature_tokens_path(party, scene[:wolf_token].id), { x: 4, y: 3 })

      expect(response).to have_http_status(:not_found)
      expect(scene[:wolf_token].reload.then { |token| [ token.x, token.y ] }).to eq(CombatHelpers::WOLF_CELL)
    end

    it "refuses the removal" do
      send_json(:delete, creature_tokens_path(party, scene[:wolf_token].id))

      expect(response).to have_http_status(:not_found)
      expect(CreatureToken.exists?(scene[:wolf_token].id)).to be(true)
    end
  end

  # Isolation matrix (docs/strategie-tests.md). The JSON body goes in the query
  # string, the shared examples sending no body.
  context "with the isolation matrix" do
    # The matrix settings (request_format, allowed_roles) go inside each
    # it_behaves_like block: the shared group defines their defaults and would
    # mask a let declared here.

    def token_of(target_party)
      @tokens ||= {}
      @tokens[target_party.id] ||= begin
        creature = create(:creature, universe: target_party.universe)
        creature_token_on(target_party, creature, [ 0, 0 ])
      end
    end

    describe "POST /parties/:party_id/creature_tokens" do
      it_behaves_like "une ressource cloisonnée à la partie" do
        let(:request_format) { :json }
        let(:allowed_roles) { :gm_only }
        let(:request_verb) { :post }
        let(:unchanged_data) { -> { CreatureToken.count } }
        let(:path_for_party) do
          lambda do |target_party|
            combat_map_for(target_party)
            creature = create(:creature, universe: target_party.universe)
            "#{creature_tokens_path(target_party)}?creature_id=#{creature.id}&x=2&y=3"
          end
        end
      end
    end

    describe "PATCH /parties/:party_id/creature_tokens/:id" do
      it_behaves_like "une ressource cloisonnée à la partie" do
        let(:request_format) { :json }
        let(:allowed_roles) { :gm_only }
        let(:request_verb) { :patch }
        let(:unchanged_data) { -> { CreatureToken.order(:id).pluck(:id, :x, :y) } }
        let(:path_for_party) { ->(target_party) { "#{creature_tokens_path(target_party, token_of(target_party).id)}?x=2&y=3" } }
        let(:other_party_resource_path) do
          ->(target_party, foreign) { "#{creature_tokens_path(target_party, token_of(foreign).id)}?x=2&y=3" }
        end
      end
    end

    describe "DELETE /parties/:party_id/creature_tokens/:id" do
      it_behaves_like "une ressource cloisonnée à la partie" do
        let(:request_format) { :json }
        let(:allowed_roles) { :gm_only }
        let(:request_verb) { :delete }
        let(:unchanged_data) { -> { CreatureToken.order(:id).pluck(:id) } }
        let(:path_for_party) { ->(target_party) { creature_tokens_path(target_party, token_of(target_party).id) } }
        let(:other_party_resource_path) do
          ->(target_party, foreign) { creature_tokens_path(target_party, token_of(foreign).id) }
        end
      end
    end
  end
end

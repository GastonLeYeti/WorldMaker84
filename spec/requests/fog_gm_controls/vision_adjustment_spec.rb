require "rails_helper"
require "json"

# Acceptance (game master settings of the fog), rules 2 and 3 for the manual
# adjustment of the vision radius:
# PATCH /parties/:party_id/characters/:id/vision_adjustment. Contract:
# spec/support/fog_gm_controls_helpers.rb; scene: spec/support/fog_of_war_helpers.rb.
RSpec.describe "Adjusting the vision radius of a character", :fog_of_war, :fog_gm_controls, :token_move,
               type: :request do
  include AccountsHelpers

  describe "isolation matrix" do
    it_behaves_like "une ressource cloisonnée à la partie" do
      let(:request_verb) { :patch }
      let(:request_format) { :json }
      let(:allowed_roles) { :gm_only }
      let(:characters_by_party) { {} }
      let(:character_of) do
        lambda do |of_party|
          characters_by_party[of_party.id] ||= create(:character, party: of_party, user: create(:user))
        end
      end
      let(:path_for_party) do
        ->(of_party) { "#{vision_adjustment_path(of_party, character_of.call(of_party).id)}?vision_adjustment=3" }
      end
      let(:other_party_resource_path) do
        lambda do |of_party, other|
          "#{vision_adjustment_path(of_party, character_of.call(other).id)}?vision_adjustment=3"
        end
      end
      let(:unchanged_data) { -> { Character.order(:id).pluck(:id, :vision_adjustment) } }

      before do
        character_of.call(party)
        character_of.call(other_party)
      end
    end
  end

  context "with the fog scene" do
    let!(:scene) { fog_scene }
    let(:party) { scene[:party] }
    let(:gm) { scene[:gm] }
    let(:map) { MapState.find(scene[:map].id) }
    let(:pawns) { scene[:pawns] }
    let(:users) { scene[:users] }
    let(:ysolde) { pawns[:a].character_id }

    around { |example| with_forgery_protection { example.run } }

    before { usable_tv_link(party) }

    def table_events = stream_messages(table_stream_of(party))
    def screen_events = stream_messages(screen_stream_of(party))

    describe "rule 3: reserved to the game master of the party, on a character of the party" do
      it "redirects a visitor to the sign-in page and keeps the adjustment" do
        patch_vision_adjustment(party, ysolde, 3, signed_in: false)

        expect(response.status == 401 || response.redirect?).to be(true)
        expect(adjustment_of(ysolde)).to eq(0)
      end

      it "answers 404 to the player who owns the character and keeps the adjustment" do
        sign_in_through_form(users[:a])
        patch_vision_adjustment(party, ysolde, 3)

        expect(response).to have_http_status(:not_found)
        expect(adjustment_of(ysolde)).to eq(0)
      end

      it "answers 404 to another player of the party and keeps the adjustment" do
        sign_in_through_form(users[:b])
        patch_vision_adjustment(party, ysolde, -3)

        expect(response).to have_http_status(:not_found)
        expect(adjustment_of(ysolde)).to eq(0)
      end

      it "answers 404 to the game master of another party and keeps the adjustment" do
        other = fog_scene
        sign_in_through_form(other[:gm])
        patch_vision_adjustment(party, ysolde, 3)

        expect(response).to have_http_status(:not_found)
        expect(adjustment_of(ysolde)).to eq(0)
      end

      it "answers 404 to the game master who forges the id of a character of another party under his own party" do
        other = fog_scene
        foreign = other[:pawns][:a].character_id
        sign_in_through_form(gm)
        patch_vision_adjustment(party, foreign, 3)

        expect(response).to have_http_status(:not_found)
        expect(adjustment_of(foreign)).to eq(0)
      end

      it "answers 404 to an unknown character id" do
        sign_in_through_form(gm)
        patch_vision_adjustment(party, Character.maximum(:id).to_i + 1000, 3)

        expect(response).to have_http_status(:not_found)
      end

      it "refuses a request of the game master without a CSRF token and keeps the adjustment" do
        sign_in_through_form(gm)
        patch_vision_adjustment(party, ysolde, 3, token: :none)

        expect(response).not_to have_http_status(:success)
        expect(adjustment_of(ysolde)).to eq(0)
      end
    end

    describe "rule 3: the adjustment is bounded from -10 to +10" do
      before { sign_in_through_form(gm) }

      [ -10, 10, 0, "-4", "+2", "7" ].each do |value|
        it "accepts #{value.inspect}" do
          patch_vision_adjustment(party, ysolde, value)

          expect(response).to have_http_status(:ok)
          expect(adjustment_of(ysolde)).to eq(Integer(value.to_s, 10))
        end
      end

      [ 11, -11, 100, "11", 2.5, "2.5", "abc", "", nil, [ 3 ], { "value" => 3 } ].each do |value|
        it "answers 422 to #{value.inspect} and keeps the adjustment" do
          pawns[:a].character.update_columns(vision_adjustment: 1)
          patch_vision_adjustment(party, ysolde, value)

          expect(response).to have_http_status(:unprocessable_content)
          expect(adjustment_of(ysolde)).to eq(1)
        end
      end

      it "answers 422 when the parameter is missing" do
        fog_controls_patch(vision_adjustment_path(party, ysolde), {})

        expect(response).to have_http_status(:unprocessable_content)
        expect(adjustment_of(ysolde)).to eq(0)
      end
    end

    describe "rule 2: the game master adjusts the radius of a character" do
      before { sign_in_through_form(gm) }

      it "answers the breakdown of the radius: base, skill, items, adjustment and total" do
        patch_vision_adjustment(party, ysolde, 3)

        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body)).to eq(
          "vision" => { "id" => ysolde, "name" => "Ysolde", "base" => 4, "skill" => 0, "items" => 0,
                        "adjustment" => 3, "total" => 7 }
        )
      end

      it "replaces the previous adjustment (it is a value, not an increment)" do
        patch_vision_adjustment(party, ysolde, 3)
        patch_vision_adjustment(party, ysolde, -1)

        expect(adjustment_of(ysolde)).to eq(-1)
      end

      it "takes no other attribute of the character from the request" do
        name = Character.find(ysolde).name
        fog_controls_patch(vision_adjustment_path(party, ysolde), { vision_adjustment: 2, name: "Forged", party_id: 0 })

        expect(Character.find(ysolde).name).to eq(name)
        expect(Character.find(ysolde).party_id).to eq(party.id)
      end

      it "recomputes the fog and broadcasts fog_updated to the table and the TV with the wider field of view" do
        go_online(party, users[:a])
        automatic = expected_visible(map, [ pawns[:a] ])
        patch_vision_adjustment(party, ysolde, 3)

        update = fog_updates(table_stream_of(party)).last
        expect(update).not_to be_nil
        visible = cells_in_state(update.fetch("map"), "visible")
        expect(visible).to eq(expected_visible(map, [ pawns[:a] ]))
        expect(visible).to be > automatic
        expect(fog_updates(screen_stream_of(party)).last.fetch("map")).to eq(update.fetch("map"))
      end

      it "narrows the field of view to one cell with -10, never to nothing" do
        go_online(party, users[:a])
        patch_vision_adjustment(party, ysolde, -10)

        visible = cells_in_state(fog_updates(table_stream_of(party)).last.fetch("map"), "visible")
        expect(visible).to include([ 2, 3 ], [ 3, 3 ])
        expect(visible).not_to include([ 2, 5 ])
      end

      it "carries the adjustment in no broadcast of the table nor of the TV" do
        go_online(party, users[:a])
        patch_vision_adjustment(party, ysolde, 3)

        expect_no_adjustment_key(table_events + screen_events)
      end

      it "keeps the hidden pawns out of the broadcasts after the change" do
        go_online(party, users[:a])
        patch_vision_adjustment(party, ysolde, 3)

        expect_no_leak(table_events + screen_events, hidden: [ pawns[:b], pawns[:d] ], unseen_kinds: %w[building])
      end

      it "on an unpublished map, stores the adjustment and sends nothing to the table nor the TV" do
        map.update_columns(published_at: nil)
        patch_vision_adjustment(party, ysolde, 3)

        expect(response).to have_http_status(:ok)
        expect(adjustment_of(ysolde)).to eq(3)
        expect(table_events).to be_empty
        expect(screen_events).to be_empty
      end
    end
  end
end

require "rails_helper"
require "json"

# Acceptance (game master settings of the fog), rule 1 and rule 3 for the
# memory of the fog: PATCH /parties/:party_id/map/fog_memory. Contract:
# spec/support/fog_gm_controls_helpers.rb; scene: spec/support/fog_of_war_helpers.rb.
RSpec.describe "Switching the memory of the fog", :fog_of_war, :fog_gm_controls, :token_move, type: :request do
  include AccountsHelpers

  describe "isolation matrix" do
    it_behaves_like "une ressource cloisonnée à la partie" do
      let(:request_verb) { :patch }
      let(:request_format) { :json }
      let(:allowed_roles) { :gm_only }
      let(:path_for_party) { ->(party) { "#{fog_memory_path(party)}?fog_memory=false" } }
      let(:unchanged_data) { -> { MapState.where(party_id: party.id).pluck(:fog_memory) } }

      before { create(:map_state, party: party) }
    end
  end

  context "with the fog scene" do
    let!(:scene) { fog_scene }
    let(:party) { scene[:party] }
    let(:gm) { scene[:gm] }
    let(:map) { MapState.find(scene[:map].id) }
    let(:pawns) { scene[:pawns] }
    let(:users) { scene[:users] }

    around { |example| with_forgery_protection { example.run } }

    before { usable_tv_link(party) }

    def table_events = stream_messages(table_stream_of(party))
    def screen_events = stream_messages(screen_stream_of(party))

    # Cells around Ysolde enter the history; player A goes offline.
    def explore_with_a
      key = go_online(party, users[:a])
      PartyVision.recompute_party(party.id)
      go_offline(key)
      PartyVision.recompute_party(party.id)
    end

    describe "rule 3: reserved to the game master of the party" do
      it "redirects a visitor to the sign-in page and keeps the memory on" do
        patch_fog_memory(party, false, signed_in: false)

        expect(response.status == 401 || response.redirect?).to be(true)
        expect(fog_memory_of(map)).to be(true)
      end

      it "answers 404 to a player of the party and keeps the memory on" do
        sign_in_through_form(users[:a])
        patch_fog_memory(party, false)

        expect(response).to have_http_status(:not_found)
        expect(fog_memory_of(map)).to be(true)
      end

      it "answers 404 to the game master of another party and keeps the memory on" do
        other = fog_scene
        sign_in_through_form(other[:gm])
        patch_fog_memory(party, false)

        expect(response).to have_http_status(:not_found)
        expect(fog_memory_of(map)).to be(true)
      end

      it "refuses a request of the game master without a CSRF token and keeps the memory on" do
        sign_in_through_form(gm)
        patch_fog_memory(party, false, token: :none)

        expect(response).not_to have_http_status(:success)
        expect(fog_memory_of(map)).to be(true)
      end

      it "answers 404 to the game master of a party without a map" do
        lonely = create(:party)
        create(:party_membership, :game_master, party: lonely, user: gm)
        sign_in_through_form(gm)
        patch_fog_memory(lonely, false)

        expect(response).to have_http_status(:not_found)
      end
    end

    describe "rule 1: the game master switches the memory" do
      before { sign_in_through_form(gm) }

      it "switches it off: 200, fog_memory false stored and answered" do
        patch_fog_memory(party, false)

        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body)).to eq("fog_memory" => false)
        expect(fog_memory_of(map)).to be(false)
      end

      it "switches it back on: 200, fog_memory true" do
        map.update_columns(fog_memory: false)
        patch_fog_memory(party, true)

        expect(response).to have_http_status(:ok)
        expect(fog_memory_of(map)).to be(true)
      end

      it "accepts the strings \"false\" and \"true\"" do
        patch_fog_memory(party, "false")
        expect(fog_memory_of(map)).to be(false)

        patch_fog_memory(party, "true")
        expect(fog_memory_of(map)).to be(true)
      end

      [ nil, "", "maybe", 0, 1, "off", [ false ] ].each do |value|
        it "answers 422 to fog_memory #{value.inspect} and keeps the memory on" do
          patch_fog_memory(party, value)

          expect(response).to have_http_status(:unprocessable_content)
          expect(fog_memory_of(map)).to be(true)
        end
      end

      it "switching off broadcasts fog_updated to the table and the TV, without any seen cell at any depth" do
        explore_with_a
        patch_fog_memory(party, false)

        expect(fog_updates(table_stream_of(party))).not_to be_empty
        expect(fog_updates(screen_stream_of(party))).not_to be_empty
        expect_binary_fog(table_events + screen_events, hidden_kinds: %w[city terrain])
      end

      it "switching off keeps the history stored" do
        explore_with_a
        before_bits = seen_bits_of(map)
        patch_fog_memory(party, false)

        expect(seen_bits_of(map)).to eq(before_bits)
      end

      it "switching back on broadcasts fog_updated with the history seen again" do
        explore_with_a
        patch_fog_memory(party, false)
        patch_fog_memory(party, true)

        update = fog_updates(table_stream_of(party)).last
        expect(cells_in_state(update.fetch("map"), "seen")).to eq(expected_visible(map, [ pawns[:a] ]))
        expect(fog_updates(screen_stream_of(party)).last.fetch("map")).to eq(update.fetch("map"))
      end

      it "with the memory off, a move of the online player broadcasts no seen cell and enriches no history" do
        explore_with_a
        patch_fog_memory(party, false)
        before_bits = seen_bits_of(map)
        go_online(party, users[:b])
        patch_move(party, pawns[:b].id, x: 13, y: 3)

        expect(response).to have_http_status(:ok)
        expect(fog_updates(table_stream_of(party))).not_to be_empty
        expect_binary_fog(table_events + screen_events, hidden_kinds: %w[city])
        expect(seen_bits_of(map)).to eq(before_bits)
      end

      it "never carries the adjustment of a character in the broadcasts" do
        pawns[:a].character.update_columns(vision_adjustment: 2)
        go_online(party, users[:a])
        patch_fog_memory(party, false)

        expect_no_adjustment_key(table_events + screen_events)
      end

      it "on an unpublished map, stores the setting and sends nothing to the table nor the TV" do
        map.update_columns(published_at: nil)
        patch_fog_memory(party, false)

        expect(response).to have_http_status(:ok)
        expect(fog_memory_of(map)).to be(false)
        expect(table_events).to be_empty
        expect(screen_events).to be_empty
      end
    end
  end
end

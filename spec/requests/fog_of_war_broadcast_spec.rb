require "rails_helper"
require "json"

# Acceptance (fog of war), HTTP side: rule 6 (recompute and broadcast on a
# move and on the publication) and the leak matrix of rule 5 on every event
# of the table and TV streams. Contract and scene:
# spec/support/fog_of_war_helpers.rb.
RSpec.describe "Fog of war on moves, publication and edits", :fog_of_war, :token_move, :map_publication,
               :map_editor, type: :request do
  include AccountsHelpers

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
  def gm_events = stream_messages(gm_stream_of(party))
  def ids_of(tokens) = tokens.map { |token| token["id"] }
  def moved_ids(messages) = messages.select { |m| m["event"] == "token_moved" }.map { |m| m["token_id"] }

  context "with player A online and players B, C, D offline" do
    before do
      go_online(party, users[:a])
      sign_in_through_form(gm)
    end

    it "moving a visible pawn inside the field of view: token_moved and fog_updated reach the table and the TV" do
      patch_move(party, pawns[:c].id, x: 1, y: 4)

      expect(response).to have_http_status(:ok)
      expect(moved_ids(table_events)).to eq([ pawns[:c].id ])
      expect(moved_ids(screen_events)).to eq([ pawns[:c].id ])
      update = fog_updates(table_stream_of(party)).last
      expect(update.fetch("tokens")).to include({ "id" => pawns[:c].id, "x" => 1, "y" => 4, "label" => "Cendrine" })
      expect(fog_updates(screen_stream_of(party)).last.except("event")).to eq(update.except("event"))
    end

    it "moving a pawn from out of sight to out of sight: the game master is told, the table and the TV learn nothing" do
      patch_move(party, pawns[:d].id, x: 16, y: 3)

      expect(response).to have_http_status(:ok)
      expect(moved_ids(gm_events)).to eq([ pawns[:d].id ])
      expect(moved_ids(table_events)).to be_empty
      expect(moved_ids(screen_events)).to be_empty
      expect_no_leak(table_events + screen_events, hidden: [ pawns[:b], pawns[:d] ], unseen_kinds: %w[building])
    end

    it "moving a visible pawn out of sight: no token_moved, the fog_updated no longer holds it" do
      patch_move(party, pawns[:c].id, x: 12, y: 3)

      expect(response).to have_http_status(:ok)
      expect(moved_ids(table_events)).to be_empty
      expect(moved_ids(screen_events)).to be_empty
      expect(ids_of(fog_updates(table_stream_of(party)).last.fetch("tokens"))).to eq([ pawns[:a].id ])
      expect(ids_of(fog_updates(screen_stream_of(party)).last.fetch("tokens"))).to eq([ pawns[:a].id ])
      expect_no_leak(table_events + screen_events, hidden: [ pawns[:b], pawns[:c], pawns[:d] ])
    end

    it "moving a hidden pawn into sight: the fog_updated holds it on its new cell" do
      patch_move(party, pawns[:d].id, x: 3, y: 2)

      update = fog_updates(table_stream_of(party)).last
      expect(update.fetch("tokens")).to include({ "id" => pawns[:d].id, "x" => 3, "y" => 2, "label" => "Dagmar" })
      expect(ids_of(fog_updates(screen_stream_of(party)).last.fetch("tokens"))).to include(pawns[:d].id)
    end

    it "moving the pawn of the online player recomputes his field of view and stores the new seen cells" do
      before_move = expected_visible(map, [ pawns[:a] ])
      patch_move(party, pawns[:a].id, x: 13, y: 2)

      expect(response).to have_http_status(:ok)
      update = fog_updates(table_stream_of(party)).last
      after_move = expected_visible(map, [ pawns[:a] ])
      expect(cells_in_state(update.fetch("map"), "visible")).to eq(after_move)
      expect(cells_in_state(update.fetch("map"), "seen")).to eq(before_move - after_move)
      expect(ids_of(update.fetch("tokens"))).to contain_exactly(pawns[:a].id, pawns[:b].id, pawns[:d].id)
      expect(kind_at(update.fetch("map"), [ 16, 1 ])).to eq("building")
    end

    it "keeps the full view on the game master stream: raw token_moved, no fog key" do
      patch_move(party, pawns[:d].id, x: 16, y: 3)

      expect(gm_events.map { |message| message["event"] }).not_to include("fog_updated")
      expect(deep_hashes(gm_events).flat_map(&:keys)).not_to include("fog")
    end

    it "a map edit on a published map reaches the table and the TV filtered" do
      patch_map(party, changes: [ { x: 17, y: 1, kind: "building" }, { x: 1, y: 2, kind: "terrain" } ])

      expect(response).to be_successful
      table_update = table_events.find { |message| message["event"] == "map_updated" }
      screen_update = screen_events.find { |message| message["event"] == "map_updated" }
      expect(table_update.fetch("map")).to eq(wire(TableProjection.map_state(MapState.find(map.id))))
      expect(kind_at(table_update.fetch("map"), [ 1, 2 ])).to eq("terrain")
      expect(kind_at(table_update.fetch("map"), [ 17, 1 ])).to be_nil
      expect(ids_of(screen_update.fetch("tokens"))).to contain_exactly(pawns[:a].id, pawns[:c].id)
      expect_no_leak(table_events + screen_events, hidden: [ pawns[:b], pawns[:d] ], unseen_kinds: %w[building])
    end

    it "leak matrix: after a series of moves and an edit, no table or TV message ever carried a hidden pawn or an unseen kind" do
      table_seen = []
      screen_seen = []
      # Each move starts by forgetting the earlier broadcasts: collect them step by step.
      steps = [
        -> { patch_move(party, pawns[:d].id, x: 16, y: 3) },
        -> { patch_move(party, pawns[:b].id, x: 13, y: 3) },
        -> { patch_move(party, pawns[:c].id, x: 1, y: 4) },
        -> { patch_map(party, changes: [ { x: 18, y: 5, kind: "building" } ]) }
      ]
      steps.each do |step|
        step.call
        expect(response).to be_successful
        table_seen.concat(table_events)
        screen_seen.concat(screen_events)
      end

      expect(table_seen.map { |message| message["event"] }).to include("fog_updated", "token_moved", "map_updated")
      expect(screen_seen.map { |message| message["event"] }).to include("fog_updated", "token_moved", "map_updated")
      expect_no_leak(table_seen, hidden: [ pawns[:b], pawns[:d] ], unseen_kinds: %w[building])
      expect_no_leak(screen_seen, hidden: [ pawns[:b], pawns[:d] ], unseen_kinds: %w[building])
    end
  end

  context "when the online player moves his own pawn" do
    before do
      go_online(party, users[:a])
      sign_in_through_form(users[:a])
    end

    it "broadcasts the same filtered state to the table and the TV" do
      patch_move(party, pawns[:a].id, x: 2, y: 2)

      expect(response).to have_http_status(:ok)
      update = fog_updates(table_stream_of(party)).last
      expect(update).not_to be_nil
      expect(fog_updates(screen_stream_of(party)).last.except("event")).to eq(update.except("event"))
    end
  end

  context "when the game master publishes the map (rule 6)" do
    before do
      map.update_columns(published_at: nil)
      go_online(party, users[:a])
      sign_in_through_form(gm)
      ActionCable.server.pubsub.clear
    end

    it "computes the fog of the online players and broadcasts it to the table and the TV" do
      post_publish(party)

      expect(response).to be_successful
      update = fog_updates(table_stream_of(party)).last
      expect(update).not_to be_nil
      expect(cells_in_state(update.fetch("map"), "visible")).to eq(expected_visible(map, [ pawns[:a] ]))
      expect(ids_of(update.fetch("tokens"))).to contain_exactly(pawns[:a].id, pawns[:c].id)
      expect(fog_updates(screen_stream_of(party)).last.except("event")).to eq(update.except("event"))
    end

    it "sends the table a filtered map_published, without any unseen kind" do
      post_publish(party)

      published = table_events.find { |message| message["event"] == "map_published" }
      expect(published.fetch("map").keys).to match_array(FogOfWarHelpers::TABLE_MAP_KEYS)
      expect_no_leak(table_events + screen_events, hidden: [ pawns[:b], pawns[:d] ], unseen_kinds: %w[building])
    end

    it "stores the cells seen at the publication: they stay seen once the player is offline" do
      post_publish(party)
      PartyPresence.unregister(ChannelPresence.find_by!(party_id: party.id, user_id: users[:a].id).connection_key)

      filtered = wire(TableProjection.map_state(MapState.find(map.id)))
      expect(cells_in_state(filtered, "seen")).to eq(expected_visible(map, [ pawns[:a] ]))
    end
  end

  context "isolation matrix on a move" do
    it "answers 404 to a player of another table moving a pawn of this one, and broadcasts nothing" do
      other = fog_scene
      sign_in_through_form(other[:users][:a])
      patch_move(party, pawns[:a].id, x: 2, y: 2)

      expect(response).to have_http_status(:not_found)
      expect(all_broadcasts).to be_empty
    end

    it "answers 404 to a player moving the pawn of another player, and broadcasts nothing" do
      sign_in_through_form(users[:a])
      patch_move(party, pawns[:d].id, x: 16, y: 3)

      expect([ 403, 404 ]).to include(response.status)
      expect(all_broadcasts).to be_empty
    end
  end
end

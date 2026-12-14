require "rails_helper"
require "json"

# Acceptance (fog of war), channel side: rules 2, 3, 4, 5 and 6 through the
# subscriptions themselves (initial states, presence of the players).
# Contract and scene: spec/support/fog_of_war_helpers.rb.
RSpec.describe "Fog of war on the party channel", :fog_of_war, type: :channel do
  include ActionCable::TestHelper
  include ActiveSupport::Testing::TimeHelpers

  let!(:scene) { fog_scene }
  let(:party) { scene[:party] }
  let(:map) { MapState.find(scene[:map].id) }
  let(:pawns) { scene[:pawns] }
  let(:users) { scene[:users] }

  before { self.class.tests PartyChannel }

  def subscribe_as(user)
    stub_connection current_user: user, tv_link: nil
    subscribe(party_id: party.id)
  end

  def initial_state = wire(transmissions.find { |message| message.stringify_keys["event"] == "initial_state" })

  describe "the initial state of a player is filtered by the server (rules 2 and 5)" do
    it "makes the subscribing player online, so that his own pawn sees around it" do
      subscribe_as(users[:a])

      expect(subscription).to be_confirmed
      expect(cells_in_state(initial_state.fetch("map"), "visible")).to eq(expected_visible(map, [ pawns[:a] ]))
    end

    it "carries only the pawns on visible cells: the pawn of an offline player in sight, never one out of sight" do
      subscribe_as(users[:a])

      expect(initial_state.fetch("tokens").map { |token| token["id"] }).to contain_exactly(pawns[:a].id, pawns[:c].id)
      expect_no_leak(initial_state, hidden: [ pawns[:b], pawns[:d] ], unseen_kinds: %w[building])
    end

    it "carries no kind for an unseen cell, at any depth" do
      subscribe_as(users[:a])
      filtered = initial_state.fetch("map")

      cells_in_state(filtered, "unseen").each { |cell| expect(kind_at(filtered, cell)).to be_nil }
    end

    it "with two players, one online and one offline, only the online one opens the fog" do
      subscribe_as(users[:b])

      visible = cells_in_state(initial_state.fetch("map"), "visible")
      expect(visible).to eq(expected_visible(map, [ pawns[:b] ]))
      expect(initial_state.fetch("tokens").map { |token| token["id"] }).to contain_exactly(pawns[:b].id, pawns[:d].id)
      expect_no_leak(initial_state, hidden: [ pawns[:a], pawns[:c] ], unseen_kinds: %w[city])
    end
  end

  describe "rule 4: the game master subscribes to the full map" do
    it "gets every kind, no fog key and every pawn, although no player is online" do
      subscribe_as(scene[:gm])

      expect(initial_state.fetch("map").keys).not_to include("fog")
      expect(initial_state.fetch("map").fetch("cells")).to eq(scene_cells)
      expect(initial_state.fetch("tokens").map { |token| token["id"] }).to match_array(pawns.values.map(&:id))
    end
  end

  describe "rule 6: the presence of a player recomputes and broadcasts the fog" do
    it "broadcasts fog_updated on the table stream when a player comes online, with the visible pawns only" do
      subscribe_as(users[:a])

      update = fog_updates(table_stream_of(party)).last
      expect(update).not_to be_nil
      expect(update.fetch("map")).to eq(wire(TableProjection.map_state(MapState.find(map.id))))
      expect(update.fetch("tokens")).to all(satisfy { |token| token.keys.sort == FogOfWarHelpers::BROADCAST_PAWN_KEYS.sort })
      expect(update.fetch("tokens").map { |token| token["id"] }).to contain_exactly(pawns[:a].id, pawns[:c].id)
    end

    it "broadcasts fog_updated when a player goes offline: his cells become seen, the pawns there disappear" do
      subscribe_as(users[:a])
      ActionCable.server.pubsub.clear
      unsubscribe

      update = fog_updates(table_stream_of(party)).last
      expect(update).not_to be_nil
      expect(cells_in_state(update.fetch("map"), "visible")).to be_empty
      expect(cells_in_state(update.fetch("map"), "seen")).to eq(expected_visible(map, [ pawns[:a] ]))
      expect(update.fetch("tokens")).to eq([])
    end

    it "recomputes when the presence of a player expires (PartyPresence.reap!)" do
      go_online(party, users[:a])
      ActionCable.server.pubsub.clear

      travel_to(PartyPresence::TTL.from_now + 1.second) { PartyPresence.reap! }

      update = fog_updates(table_stream_of(party)).last
      expect(update).not_to be_nil
      expect(cells_in_state(update.fetch("map"), "visible")).to be_empty
    end

    it "sends the same filtered state to the TV screen while a usable link exists" do
      usable_tv_link(party)
      subscribe_as(users[:a])

      update = fog_updates(screen_stream_of(party)).last
      expect(update).not_to be_nil
      expect(update.except("event")).to eq(fog_updates(table_stream_of(party)).last.except("event"))
    end

    it "never sends a fog_updated nor a filtered map on the game master stream" do
      subscribe_as(users[:a])

      gm_messages = stream_messages(gm_stream_of(party))
      expect(gm_messages.map { |message| message["event"] }).not_to include("fog_updated")
      expect(deep_hashes(gm_messages).map(&:keys).flatten).not_to include("fog")
    end

    it "broadcasts nothing about the fog while the map is unpublished" do
      map.update_columns(published_at: nil)
      subscribe_as(users[:a])

      expect(fog_updates(table_stream_of(party))).to be_empty
      expect(initial_state.fetch("map")).to be_nil
    end
  end

  describe "rule 3: the history survives the connections" do
    it "shows a returning player the cells seen during an earlier connection as seen, kinds known, no pawn" do
      subscribe_as(users[:a])
      unsubscribe
      expect(MapState.find(map.id).seen_cells).not_to be_blank

      subscribe_as(users[:b])
      filtered = initial_state.fetch("map")
      seen_earlier = expected_visible(map, [ pawns[:a] ])
      expect(cells_in_state(filtered, "seen")).to eq(seen_earlier)
      expect(kind_at(filtered, [ 2, 5 ])).to eq("city")
      expect(initial_state.fetch("tokens").map { |token| token["id"] }).not_to include(pawns[:a].id, pawns[:c].id)
    end

    it "only grows: a cell seen once stays at least seen after the player left and came back elsewhere" do
      first_view = expected_visible(map, [ pawns[:a] ])
      subscribe_as(users[:a])
      unsubscribe
      TokenPosition.find(pawns[:a].id).update!(x: 0, y: 6)

      subscribe_as(users[:a])
      known = cells_in_state(initial_state.fetch("map"), "seen") | cells_in_state(initial_state.fetch("map"), "visible")
      expect(known).to be >= first_view.to_set
      expect(known).to include([ 3, 2 ])
    end
  end

  describe "isolation matrix: whoever is not a member of the party receives nothing" do
    it "rejects a stranger, with nothing transmitted" do
      subscribe_as(create(:user))

      expect(subscription).to be_rejected
      expect(transmissions).to be_empty
    end

    it "rejects a player of another table, with nothing transmitted" do
      other = fog_scene
      subscribe_as(other[:users][:a])

      expect(subscription).to be_rejected
      expect(transmissions).to be_empty
    end

    it "sends the fog of a party on its own streams only" do
      other = fog_scene
      subscribe_as(users[:a])

      expect(stream_messages(table_stream_of(other[:party]))).to be_empty
      expect(stream_messages(screen_stream_of(other[:party]))).to be_empty
    end
  end
end

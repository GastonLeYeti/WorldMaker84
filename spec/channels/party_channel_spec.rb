require "rails_helper"
require "json"

# Acceptance (Trello k7akW0kn "Canal de la partie : abonnement réservé aux
# membres et état initial de la carte filtré selon le rôle"). Contract at the
# top of spec/support/party_channel_helpers.rb.
RSpec.describe "Party channel", :party_channel, type: :channel do
  let(:channel_class) { PartyChannel }
  let!(:table) { table_of_three }
  let(:party) { table[0] }
  let(:gm) { table[1] }
  let(:player) { table[2] }
  let!(:map) { detailed_map_for(party) }

  # Party Y, whose members are not members of X (= party).
  let(:other_table) { table_of_three }
  let(:other_party) { other_table[0] }
  let(:other_gm) { other_table[1] }
  let(:other_player) { other_table[2] }

  before { self.class.tests channel_class }

  def expect_rejected_with_nothing_received
    expect(subscription).to be_rejected
    expect(subscription.streams).to be_empty
    expect(transmissions).to be_empty
  end

  describe "criterion 1: an anonymous user, a non-member account or the member of another party " \
           "trying to subscribe to the party channel is rejected at the channel level and receives nothing" do
    it "rejects an anonymous connection (no account, no TV link)" do
      subscribe_as(nil, party.id)

      expect_rejected_with_nothing_received
    end

    it "rejects a signed-in account that is not a member of the party" do
      subscribe_as(create(:user), party.id)

      expect_rejected_with_nothing_received
    end

    it "rejects the game master of another party who forges the id of the party" do
      subscribe_as(other_gm, party.id)

      expect_rejected_with_nothing_received
    end

    it "rejects a player of another party who forges the id of the party" do
      subscribe_as(other_player, party.id)

      expect_rejected_with_nothing_received
    end

    it "rejects an account invited to the party whose invitation is still pending (not a member)" do
      invitee = create(:user)
      create(:party_invitation, party: party, creator: gm, invited_user: invitee)

      subscribe_as(invitee, party.id)

      expect_rejected_with_nothing_received
    end

    it "rejects a subscription to an unknown party, even for a game master" do
      subscribe_as(gm, party.id + 1_000_000)

      expect_rejected_with_nothing_received
    end

    it "rejects a subscription without party id" do
      stub_connection current_user: gm, tv_link: nil
      subscribe

      expect_rejected_with_nothing_received
    end

    it "accepts the game master and a player of the party (the members)" do
      subscribe_as(gm, party.id)
      expect(subscription).to be_confirmed

      subscribe_as(player, party.id)
      expect(subscription).to be_confirmed
    end
  end

  describe "criterion 2: a subscribed player receives an initial state without any key or data " \
           "reserved to the game master" do
    before { subscribe_as(player, party.id) }

    it "transmits exactly one initial state to the player" do
      expect(initial_states.size).to eq(1)
    end

    it "carries the player view of the map (TableProjection), never the game master one" do
      expect(initial_states.first.keys).to contain_exactly("event", "map", "presence", "tokens")
      expect(initial_states.first["map"]).to eq(deep_stringify(TableProjection.map_state(map.reload)))
    end

    it "only carries allow-listed keys in the map of the player" do
      keys = initial_states.first.fetch("map").keys

      expect(keys - PartyChannelHelpers::TABLE_MAP_KEYS).to be_empty
      expect(keys).to include(*PartyChannelHelpers::REQUIRED_TABLE_MAP_KEYS)
    end

    it "carries the size of the grid, but no cell kind while no pawn of an online player sees it (fog of war)" do
      received = deep_stringify(initial_states.first["map"])

      expect(received.slice("width", "height")).to eq("width" => 5, "height" => 3)
      expect(received.fetch("cells").flatten.compact).to be_empty
    end

    it "streams the player from the table stream only, never from the game master stream" do
      expect(subscription.streams).to contain_exactly(table_stream(party))
      expect(subscription.streams).not_to include(gm_stream(party))
    end

    it "never exposes an e-mail address of a member nor a model internal in the initial state" do
      payload = JSON.generate(received_messages)

      [ gm, player ].each { |user| expect(payload).not_to include(user.email) }
      expect(payload).not_to match(/"(email|party_id|created_at|updated_at)"/)
    end
  end

  describe "criterion 3: the game master of the party subscribing receives the complete map " \
           "(grid, cell kinds, start point)" do
    before { subscribe_as(gm, party.id) }

    it "transmits exactly one initial state carrying the game master view of the map" do
      expect(initial_states.size).to eq(1)
      expect(initial_states.first["map"]).to eq(deep_stringify(GmProjection.map_state(map.reload)))
    end

    it "carries the grid, every cell kind and the start point" do
      received = normalized_map(initial_states.first["map"])

      expect(received.slice(*PartyChannelHelpers::GM_MAP_KEYS)).to eq(
        "width" => 5, "height" => 3,
        "cells" => map.cells.map { |row| row.map(&:to_s) },
        "start_points" => [ [ 2, 1 ] ]
      )
    end

    it "streams the game master from the game master stream of the party" do
      expect(subscription).to be_confirmed
      expect(subscription.streams).to include(gm_stream(party))
    end

    it "never exposes an e-mail address of a member in the initial state" do
      payload = JSON.generate(received_messages)

      [ gm, player ].each { |user| expect(payload).not_to include(user.email) }
    end

    it "transmits an initial state with no map when the party has no map yet" do
      party_without_map, game_master, = table_of_three
      subscribe_as(game_master, party_without_map.id)

      expect(subscription).to be_confirmed
      expect(initial_states.last.except("presence")).to eq("event" => "initial_state", "map" => nil)
    end
  end

  describe "the initial state is sent to the subscriber only" do
    it "is transmitted, not broadcast to the streams of the party" do
      # Opening the subscription may broadcast the presence change of the
      # table, but never the initial state itself.
      subscribe_as(player, party.id)
      subscribe_as(gm, party.id)

      streams = [ table_stream(party), gm_stream(party) ]
      sent = streams.flat_map { |stream| broadcasts(stream).map { |raw| JSON.parse(raw)["event"] } }
      expect(sent).not_to include("initial_state")
    end
  end

  describe "criterion 4: a subscribed client (game master or player) trying to perform an action " \
           "on the channel (edit the map, move, broadcast) gets nothing executed: the channel is receive-only" do
    it "defines no action method besides subscribed and unsubscribed" do
      expect(channel_class.action_methods.to_a - %w[subscribed unsubscribed]).to be_empty
    end

    it "defines no public instance method besides subscribed and unsubscribed" do
      expect(channel_class.public_instance_methods(false).map(&:to_s) - %w[subscribed unsubscribed]).to be_empty
    end

    forged = {
      "update_map" => { "cells" => [ [ "wall" ] ], "width" => 1, "height" => 1 },
      "update" => { "width" => 1 },
      "move_token" => { "x" => 0, "y" => 0 },
      "move" => { "x" => 0, "y" => 0 },
      "broadcast" => { "event" => "initial_state", "map" => nil },
      "speak" => { "message" => "hello" },
      "receive" => { "event" => "initial_state", "map" => nil },
      "roll_dice" => { "dice" => "1d20" }
    }

    { "game master" => :gm, "player" => :player }.each do |role, member|
      forged.each do |action, data|
        it "ignores a forged perform of '#{action}' by the #{role}: the map is unchanged, nothing is sent" do
          subscribe_as(public_send(member), party.id)
          before_map = map.reload.attributes
          before_transmissions = transmissions.size

          before_broadcasts = broadcasts_count

          begin
            perform(action, data)
          rescue StandardError
            nil
          end

          expect(broadcasts_count).to eq(before_broadcasts)
          expect(map.reload.attributes).to eq(before_map)
          expect(transmissions.size).to eq(before_transmissions)
        end
      end
    end
  end

  describe "criterion 5: with two parties X and Y, an event broadcast on the channel of X " \
           "is not received by a member of Y who is not a member of X" do
    it "never streams a member of Y from a stream of X" do
      [ other_gm, other_player ].each do |member_of_y|
        subscribe_as(member_of_y, other_party.id)

        expect(subscription).to be_confirmed
        expect(subscription.streams).not_to be_empty
        expect(subscription.streams.none? { |stream| party_stream?(stream, party) }).to be(true)
      end
    end

    it "names the streams after the party of the subscription, whatever the parameters" do
      stub_connection current_user: other_player, tv_link: nil
      subscribe(party_id: other_party.id.to_s, id: party.id, party: party.id)

      expect(subscription.streams).to contain_exactly(table_stream(other_party))
    end

    it "does not deliver to a member of Y an event broadcast on the table and game master streams of X" do
      subscribe_as(other_player, other_party.id)
      streams_of_y = subscription.streams

      expect do
        ActionCable.server.broadcast(table_stream(party), { "event" => "x_only" })
        ActionCable.server.broadcast(gm_stream(party), { "event" => "x_only" })
      end.not_to have_broadcasted_to(table_stream(other_party))
      expect(streams_of_y & [ table_stream(party), gm_stream(party) ]).to be_empty
    end
  end
end

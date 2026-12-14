require "rails_helper"
require "json"

# Acceptance (Trello ULioS5NQ "Publication explicite de la carte"), criterion
# 1 (channel side) and the player side of criterion 4. Contracts at the top of
# spec/support/map_publication_helpers.rb and spec/support/party_channel_helpers.rb.
RSpec.describe "Party channel and map publication", :party_channel, type: :channel do
  let!(:table) { table_of_three }
  let(:party) { table[0] }
  let(:gm) { table[1] }
  let(:player) { table[2] }
  let!(:map) { detailed_map_for(party, published: false) }

  before { self.class.tests PartyChannel }

  # Keys that would carry map data, at any depth of the received messages.
  def map_data_keys_received
    keys = received_messages.flat_map { |message| collect_keys(message) }
    keys & %w[width height cells start_points tokens token_positions pawns]
  end

  def collect_keys(value)
    case value
    when Hash then value.keys.map(&:to_s) + value.values.flat_map { |item| collect_keys(item) }
    when Array then value.flat_map { |item| collect_keys(item) }
    else []
    end
  end

  describe "criterion 1 (channel): given an unpublished map, a player of the party subscribing receives " \
           "no map data, while the game master receives the complete map" do
    it "sends the player an initial state without map (map nil)" do
      subscribe_as(player, party.id)

      expect(subscription).to be_confirmed
      expect(initial_states.size).to eq(1)
      expect(initial_states.first.except("presence")).to eq("event" => "initial_state", "map" => nil)
    end

    it "sends the player no dimension, cell, start point nor pawn in any message" do
      subscribe_as(player, party.id)

      expect(map_data_keys_received).to be_empty
      expect(JSON.generate(received_messages)).not_to match(/wall|city|building|terrain/)
    end

    it "sends the game master the complete map (GmProjection) although it is unpublished" do
      subscribe_as(gm, party.id)

      expect(initial_states.first["map"]).to eq(deep_stringify(GmProjection.map_state(map.reload)))
      expect(normalized_map(initial_states.first["map"])).to include("width" => 5, "height" => 3,
                                                                     "start_points" => [ [ 2, 1 ] ])
    end
  end

  describe "criterion 4 (player side): once the game master has published the map, the player receives " \
           "the map state filtered for his role, the same as defined by the party channel ticket" do
    before { map.update_columns(published_at: Time.utc(2026, 11, 21, 15, 0, 0)) }

    it "sends the player the TableProjection of the published map on subscription" do
      subscribe_as(player, party.id)

      expect(initial_states.first["map"]).to eq(deep_stringify(TableProjection.map_state(map.reload)))
    end

    it "still keeps the start point out of what the player receives" do
      subscribe_as(player, party.id)

      expect(initial_states.first.fetch("map").keys.map(&:to_s).grep(/start|spawn|depart/)).to be_empty
    end
  end
end

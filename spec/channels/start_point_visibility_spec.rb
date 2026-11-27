require "rails_helper"

RSpec.describe "Start point visibility", :party_channel, type: :channel do
  let(:channel_class) { PartyChannel }
  let(:parties) { table_of_three }
  let(:party) { parties[0] }
  let(:player) { parties[2] }
  let!(:map) { detailed_map_for(party) }

  before { self.class.tests channel_class }

  def start_point_keys(hash) = hash.keys.map(&:to_s).grep(/start|spawn|depart/)

  it "keeps the start point out of the table projection" do
    projected = TableProjection.map_state(map)

    expect(start_point_keys(projected)).to be_empty
    expect(JSON.generate(projected)).not_to include("start")
  end

  it "keeps the start point out of the initial state sent to a player" do
    subscribe_as(player, party.id)

    expect(start_point_keys(initial_states.first.fetch("map"))).to be_empty
  end

  it "still gives the start point to the game master projection" do
    expect(GmProjection.map_state(map)).to include(start_points: [ [ 2, 1 ] ])
  end
end

require "rails_helper"
require "json"

# Acceptance (game master settings of the fog), channel side: the game master
# receives the setting and the breakdown of the radii in his initial state; a
# player receives neither, and a binary fog when the memory is off. Contract:
# spec/support/fog_gm_controls_helpers.rb; scene: spec/support/fog_of_war_helpers.rb.
RSpec.describe "Game master settings of the fog on the party channel", :fog_of_war, :fog_gm_controls, type: :channel do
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

  # Cells around Ysolde enter the history, then player A goes offline.
  def explore_with_a
    key = go_online(party, users[:a])
    PartyVision.recompute_party(party.id)
    go_offline(key)
  end

  describe "the game master" do
    before { pawns[:a].character.update_columns(vision_adjustment: 3) }

    it "receives fog_memory true by default" do
      subscribe_as(scene[:gm])

      expect(initial_state.fetch("fog_memory")).to be(true)
    end

    it "receives fog_memory false once switched off" do
      map.update_columns(fog_memory: false)
      subscribe_as(scene[:gm])

      expect(initial_state.fetch("fog_memory")).to be(false)
    end

    it "receives the breakdown of the radius of every character of the party (GmProjection.vision)" do
      subscribe_as(scene[:gm])

      expect(initial_state.fetch("vision")).to eq(wire(GmProjection.vision(Party.find(party.id))))
      ysolde = initial_state.fetch("vision").find { |entry| entry["name"] == "Ysolde" }
      expect(ysolde.slice("adjustment", "total")).to eq("adjustment" => 3, "total" => 7)
    end
  end

  describe "a player" do
    before { pawns[:b].character.update_columns(vision_adjustment: 4) }

    it "receives no adjustment, his own nor another player's, at any depth" do
      subscribe_as(users[:a])

      expect_no_adjustment_key(initial_state)
    end

    it "receives a binary fog when the memory is off: no seen cell, no kind of the history" do
      explore_with_a
      map.update_columns(fog_memory: false)
      subscribe_as(users[:b])

      expect_binary_fog(initial_state, hidden_kinds: %w[city])
      expect(cells_in_state(initial_state.fetch("map"), "visible")).to eq(expected_visible(map, [ pawns[:b] ]))
    end

    it "receives the history again once the memory is back on" do
      explore_with_a
      map.update_columns(fog_memory: false)
      map.update_columns(fog_memory: true)
      subscribe_as(users[:b])

      expect(cells_in_state(initial_state.fetch("map"), "seen")).to include([ 2, 3 ], [ 2, 5 ])
    end
  end
end

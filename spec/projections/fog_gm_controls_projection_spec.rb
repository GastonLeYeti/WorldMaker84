require "rails_helper"
require "json"

# Acceptance (game master settings of the fog), projection side: rule 1
# (memory switched off: binary fog, history kept but neither read nor
# enriched), rule 2 (the adjustment widens the field of view, broken down for
# the game master) and rule 3 (the adjustment never reaches the table nor the
# TV). Contract: spec/support/fog_gm_controls_helpers.rb; scene:
# spec/support/fog_of_war_helpers.rb.
RSpec.describe "Game master settings of the fog in the projections", :fog_of_war, :fog_gm_controls do
  let!(:scene) { fog_scene }
  let(:party) { scene[:party] }
  let(:map) { MapState.find(scene[:map].id) }
  let(:pawns) { scene[:pawns] }
  let(:users) { scene[:users] }

  def table_map = wire(TableProjection.map_state(MapState.find(map.id)))
  def tv_state = wire(TvProjection.initial_state(Party.find(party.id)))
  def switch_memory(value) = MapState.find(map.id).update_columns(fog_memory: value)

  # Player A goes online then offline: the cells around Ysolde are in the
  # history ("seen"), nothing is currently visible.
  def explore_with_a
    key = go_online(party, users[:a])
    PartyVision.recompute_party(party.id)
    go_offline(key)
    PartyVision.recompute_party(party.id)
  end

  describe "rule 1: memory switched on (default), the history is shown" do
    it "shows the cells explored by A as seen once A is offline" do
      explore_with_a

      expect(cells_in_state(table_map, "seen")).to eq(expected_visible(map, [ pawns[:a] ]))
    end
  end

  describe "rule 1: memory switched off, the fog is binary" do
    before { explore_with_a }

    it "marks no cell as seen: every cell out of sight is unseen" do
      switch_memory(false)

      expect(table_map.fetch("fog").flatten.uniq).to eq([ "unseen" ])
    end

    it "gives no kind to a cell of the history: the city on [2, 5] explored by A is nil" do
      switch_memory(false)

      expect(kind_at(table_map, [ 2, 5 ])).to be_nil
      expect(table_map.fetch("cells").flatten.compact).to be_empty
    end

    it "keeps the currently visible cells visible, with their kind" do
      switch_memory(false)
      go_online(party, users[:b])

      filtered = table_map
      expect(cells_in_state(filtered, "visible")).to eq(expected_visible(map, [ pawns[:b] ]))
      expect(cells_in_state(filtered, "seen")).to be_empty
      expect(kind_at(filtered, [ 16, 1 ])).to eq("building")
    end

    it "keeps the TV initial state binary at any depth, without the kinds of the history" do
      switch_memory(false)

      expect_binary_fog(tv_state, hidden_kinds: %w[city terrain])
    end

    it "keeps the stored history untouched (not erased)" do
      before_bits = seen_bits_of(map)
      switch_memory(false)
      table_map

      expect(seen_bits_of(map)).to eq(before_bits)
      expect(before_bits.bytes.any?(&:positive?)).to be(true)
    end

    it "does not enrich the history with the cells seen while it is off" do
      switch_memory(false)
      before_bits = seen_bits_of(map)
      key = go_online(party, users[:b])
      PartyVision.recompute_party(party.id)
      go_offline(key)
      PartyVision.recompute_party(party.id)

      expect(seen_bits_of(map)).to eq(before_bits)
    end

    it "shows the history again once switched back on: A's cells seen, B's cells (seen while off) unseen" do
      switch_memory(false)
      key = go_online(party, users[:b])
      PartyVision.recompute_party(party.id)
      go_offline(key)
      PartyVision.recompute_party(party.id)
      switch_memory(true)

      filtered = table_map
      expect(cells_in_state(filtered, "seen")).to eq(expected_visible(map, [ pawns[:a] ]))
      expect(cells_in_state(filtered, "unseen")).to include([ 14, 3 ], [ 16, 1 ])
      expect(kind_at(filtered, [ 16, 1 ])).to be_nil
      expect(kind_at(filtered, [ 2, 5 ])).to eq("city")
    end
  end

  describe "rule 2: the adjustment widens or narrows the field of view on the table" do
    before { go_online(party, users[:a]) }

    it "with +3 on Ysolde, the visible cells are those of a radius of 7, more than with the automatic 4" do
      automatic = expected_visible(map, [ pawns[:a] ])
      pawns[:a].character.update_columns(vision_adjustment: 3)

      visible = cells_in_state(table_map, "visible")
      expect(Rules::VisionRadius.call(character: Character.find(pawns[:a].character_id)).radius).to eq(7)
      expect(visible).to eq(expected_visible(map, [ pawns[:a] ]))
      expect(visible).to be > automatic
    end

    it "with -10 on Ysolde, she still sees one cell around her (radius 1)" do
      pawns[:a].character.update_columns(vision_adjustment: -10)

      visible = cells_in_state(table_map, "visible")
      expect(visible).to include([ 2, 3 ], [ 3, 3 ])
      expect(visible).not_to include([ 5, 3 ], [ 2, 5 ])
    end
  end

  describe "rule 2: GmProjection.vision breaks the radius down for the game master" do
    before do
      pawns[:a].character.update_columns(vision_adjustment: 3)
      pawns[:b].character.update_columns(vision_adjustment: -2)
    end

    let(:entries) { wire(GmProjection.vision(Party.find(party.id))) }

    it "lists every character of the party, ordered by id, with exactly the allowed keys" do
      expect(entries.map { |entry| entry["id"] }).to eq(Character.where(party_id: party.id).order(:id).ids)
      entries.each { |entry| expect(entry.keys).to match_array(FogGmControlsHelpers::VISION_ENTRY_KEYS) }
    end

    it "gives base, skill, items, adjustment and total: Ysolde 4 + 0 + 0 + 3 = 7, Brannoc 4 + 0 + 0 - 2 = 2" do
      by_name = entries.index_by { |entry| entry["name"] }

      expect(by_name["Ysolde"].slice("base", "skill", "items", "adjustment", "total"))
        .to eq("base" => 4, "skill" => 0, "items" => 0, "adjustment" => 3, "total" => 7)
      expect(by_name["Brannoc"].slice("base", "skill", "items", "adjustment", "total"))
        .to eq("base" => 4, "skill" => 0, "items" => 0, "adjustment" => -2, "total" => 2)
    end

    it "never carries a character of another party" do
      other = fog_scene
      other[:pawns][:a].character.update_columns(vision_adjustment: 5)

      expect(entries.map { |entry| entry["id"] }).not_to include(other[:pawns][:a].character_id)
    end

    it "carries no e-mail nor account id" do
      json = JSON.generate(entries)

      users.each_value { |user| expect(json).not_to include(user.email) }
      expect(deep_key_names(entries)).not_to include("user_id", "email")
    end
  end

  describe "rule 3: the adjustment never reaches the table nor the TV" do
    before do
      pawns[:a].character.update_columns(vision_adjustment: 3)
      go_online(party, users[:a])
    end

    it "is in no table projection (map, pawns)" do
      fresh = MapState.find(map.id)

      expect_no_adjustment_key(TableProjection.map_state(fresh))
      expect_no_adjustment_key(TableProjection.tokens(fresh, users[:a]))
    end

    it "is in no TV projection" do
      expect_no_adjustment_key(tv_state)
    end
  end
end

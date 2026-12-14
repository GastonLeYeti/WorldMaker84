require "rails_helper"
require "json"

# Acceptance (fog of war: three states per cell, shared vision of the online
# players, server-side filtering), projection side: rules 1, 2, 4 and 5.
# Contract and scene: spec/support/fog_of_war_helpers.rb.
RSpec.describe "Fog of war in the projections", :fog_of_war do
  let!(:scene) { fog_scene }
  let(:party) { scene[:party] }
  let(:map) { MapState.find(scene[:map].id) }
  let(:pawns) { scene[:pawns] }
  let(:users) { scene[:users] }
  let(:viewer) { users[:a] }

  def table_map = wire(TableProjection.map_state(MapState.find(map.id)))
  def table_tokens(user = viewer) = wire(TableProjection.tokens(MapState.find(map.id), user))
  def tv_tokens = wire(TvProjection.tokens(MapState.find(map.id)))

  it "starts from a radius of 4 for every sheet of the scene (no Vision skill)" do
    pawns.each_value { |pawn| expect(Rules::VisionRadius.call(character: pawn.character).radius).to eq(4) }
  end

  describe "rule 1: each cell of the player map is in exactly one of three states computed by the server" do
    before { go_online(party, users[:a]) }

    it "gives the table map exactly width, height, cells and fog, fog[y][x] among unseen, seen and visible" do
      filtered = table_map

      expect(filtered.keys).to match_array(FogOfWarHelpers::TABLE_MAP_KEYS)
      expect(filtered["fog"].size).to eq(map.height)
      expect(filtered["fog"]).to all(satisfy { |row| row.size == map.width })
      expect(filtered["fog"].flatten.uniq - FogOfWarHelpers::STATES).to be_empty
      expect(filtered["cells"].size).to eq(map.height)
      expect(filtered["cells"]).to all(satisfy { |row| row.size == map.width })
    end

    it "marks as visible exactly the cells in the field of view of the online pawn" do
      expect(cells_in_state(table_map, "visible")).to eq(expected_visible(map, [ pawns[:a] ]))
    end

    it "marks as unseen every cell never in sight, here the whole side behind the wall column" do
      unseen = cells_in_state(table_map, "unseen")

      expect(unseen).to include([ 14, 3 ], [ 15, 3 ], [ 16, 1 ], [ 19, 6 ], [ 9, 0 ])
      expect(unseen).to eq(all_cells(map).to_set - expected_visible(map, [ pawns[:a] ]))
    end

    it "keeps the cell right behind the wall on [4, 3] out of sight (walls block the view)" do
      expect(expected_visible(map, [ pawns[:a] ])).not_to include([ 5, 3 ])
      expect(cells_in_state(table_map, "visible")).to include([ 4, 3 ])
      expect(cells_in_state(table_map, "visible")).not_to include([ 5, 3 ])
    end
  end

  describe "rule 2: currently visible is the union of the fields of view of the pawns of the online players" do
    it "sees nothing while no player is online, not even around the pawns" do
      expect(cells_in_state(table_map, "visible")).to be_empty
      expect(table_tokens).to be_empty
      expect(tv_tokens).to be_empty
    end

    it "with two players, one online and one offline, only the online one contributes to the vision" do
      go_online(party, users[:a])

      visible = cells_in_state(table_map, "visible")
      expect(visible).to eq(expected_visible(map, [ pawns[:a] ]))
      expect(visible).not_to include([ 14, 3 ], [ 15, 3 ])
    end

    it "unites the fields of view of two online players, for everyone alike" do
      go_online(party, users[:a])
      go_online(party, users[:b])

      union = expected_visible(map, [ pawns[:a], pawns[:b] ])
      expect(cells_in_state(table_map, "visible")).to eq(union)
      expect(wire(TableProjection.map_state(MapState.find(map.id)))).to eq(table_map)
      expect(wire(TvProjection.map_payload(MapState.find(map.id))).fetch("map")).to eq(table_map)
    end

    it "gives the same map to every player whoever is looking, and to the TV" do
      go_online(party, users[:a])

      payload = wire(TvProjection.initial_state(Party.find(party.id)))
      expect(payload.fetch("map")).to eq(table_map)
    end

    it "uses the radius of Rules::VisionRadius: a Vision skill widens the field of view to 6" do
      character = pawns[:a].character
      character.bonus_skill.update!(name: "Vision")
      expect(Rules::VisionRadius.call(character: Character.find(character.id)).radius).to eq(6)
      go_online(party, users[:a])

      expected = expected_visible(map, [ pawns[:a] ])
      expect(expected).to include([ 6, 0 ])
      expect(cells_in_state(table_map, "visible")).to eq(expected)
    end

    it "gives the game master and the TV no vision of their own" do
      go_online(party, scene[:gm])
      PartyPresence.register(party_id: party.id, kind: "tv")

      expect(cells_in_state(table_map, "visible")).to be_empty
    end
  end

  describe "rule 4: the game master is under no fog" do
    before { go_online(party, users[:a]) }

    it "keeps every cell kind in GmProjection.map_state, with no fog key and no nil cell" do
      gm_map = wire(GmProjection.map_state(MapState.find(map.id)))

      expect(gm_map.keys).not_to include("fog")
      expect(gm_map.fetch("cells")).to eq(scene_cells)
    end

    it "keeps every pawn in GmProjection.tokens, hidden ones included" do
      ids = wire(GmProjection.tokens(MapState.find(map.id))).map { |token| token["id"] }

      expect(ids).to match_array(pawns.values.map(&:id))
    end
  end

  describe "rule 5: what a player and the TV receive is filtered by the server" do
    before { go_online(party, users[:a]) }

    it "sends no kind for an unseen cell: neither terrain, nor wall, nor anything" do
      filtered = table_map
      cells_in_state(filtered, "unseen").each { |cell| expect(kind_at(filtered, cell)).to be_nil, "cell #{cell}" }
      expect(kind_at(filtered, [ 16, 1 ])).to be_nil
      expect(kind_at(filtered, [ 9, 0 ])).to be_nil
    end

    it "sends the kind of a visible cell, wall included" do
      filtered = table_map

      expect(kind_at(filtered, [ 4, 3 ])).to eq("wall")
      expect(kind_at(filtered, [ 2, 5 ])).to eq("city")
      expect(kind_at(filtered, [ 1, 1 ])).to eq("terrain")
    end

    it "keeps the start point out of the table map" do
      map.update_columns(start_points: [ [ 0, 0 ] ])

      expect(table_map.keys).not_to include("start_points", "start_point")
    end

    it "gives a player only the pawns on visible cells, with mine for his own" do
      expect(table_tokens).to match_array([
        { "id" => pawns[:a].id, "x" => 2, "y" => 3, "label" => "Ysolde", "mine" => true },
        { "id" => pawns[:c].id, "x" => 3, "y" => 4, "label" => "Cendrine", "mine" => false }
      ])
    end

    it "gives a player whose own pawn is out of sight no trace of it either" do
      expect(table_tokens(users[:b]).map { |token| token["id"] }).to contain_exactly(pawns[:a].id, pawns[:c].id)
    end

    it "gives the TV the same visible pawns, without mine" do
      expect(tv_tokens).to match_array([
        { "id" => pawns[:a].id, "x" => 2, "y" => 3, "label" => "Ysolde" },
        { "id" => pawns[:c].id, "x" => 3, "y" => 4, "label" => "Cendrine" }
      ])
    end

    it "leaks neither a hidden pawn nor an unseen kind in the TV initial state, at any depth" do
      payload = TvProjection.initial_state(Party.find(party.id))

      expect_no_leak(payload, hidden: [ pawns[:b], pawns[:d] ], unseen_kinds: %w[building])
      expect(JSON.generate(payload)).not_to include("start_points")
    end

    it "builds no token_moved for the TV about a pawn out of sight" do
      expect(TvProjection.token_moved(TokenPosition.find(pawns[:d].id))).to be_nil
      expect(wire(TvProjection.token_moved(TokenPosition.find(pawns[:c].id)))).to include("token_id" => pawns[:c].id)
    end
  end

  describe "rule 3: the history of the seen cells belongs to the party and is stored in the database" do
    it "stores it in map_states.seen_cells, a binary column that is never null" do
      column = MapState.columns_hash.fetch("seen_cells")

      expect(column.type).to eq(:binary)
      expect(column.null).to be(false)
    end

    it "keeps as seen, with their kind but without pawn, the cells seen while a player was online" do
      key = go_online(party, users[:a])
      seen_while_online = expected_visible(map, [ pawns[:a] ])
      go_offline(key)

      filtered = table_map
      expect(cells_in_state(filtered, "visible")).to be_empty
      expect(cells_in_state(filtered, "seen")).to eq(seen_while_online)
      expect(kind_at(filtered, [ 2, 5 ])).to eq("city")
      expect(table_tokens).to be_empty
    end

    it "is shared by the party: another player and the TV read the same seen cells" do
      key = go_online(party, users[:a])
      go_offline(key)
      go_online(party, users[:b])

      filtered = table_map
      expect(cells_in_state(filtered, "seen")).to eq(expected_visible(map, [ pawns[:a] ]) - expected_visible(map, [ pawns[:b] ]))
      expect(cells_in_state(filtered, "visible")).to eq(expected_visible(map, [ pawns[:b] ]))
      expect(wire(TvProjection.map_payload(MapState.find(map.id))).fetch("map")).to eq(filtered)
    end

    it "is separate for each party" do
      other = fog_scene
      go_online(party, users[:a])

      other_map = wire(TableProjection.map_state(MapState.find(other[:map].id)))
      expect(other_map.fetch("fog").flatten.uniq).to eq([ "unseen" ])
    end
  end
end

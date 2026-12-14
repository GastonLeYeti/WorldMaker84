require "rails_helper"
require "json"

# Acceptance (Trello k7akW0kn), criteria 2 and 3: contract tests of the two
# projections of the map. Contract at the top of
# spec/support/party_channel_helpers.rb.
RSpec.describe "Map state projections", :party_channel do
  let!(:table) { table_of_three }
  let(:party) { table[0] }
  let(:map) { detailed_map_for(party).reload }

  # Makes every bulk serialization of the model raise, so that only an
  # explicit allow-list of fields can build the projection.
  def forbid_bulk_serialization(record)
    PartyChannelHelpers::BULK_SERIALIZERS.each do |method|
      allow(record).to receive(method).and_raise("#{method} called on #{record.class}: list the fields explicitly")
    end
  end

  describe "TableProjection.map_state (criterion 2: no key or data reserved to the game master in the player view)" do
    subject(:projected) { deep_stringify(TableProjection.map_state(map)) }

    it "returns a Hash whose keys are all in the allow-list of the player view" do
      expect(projected).to be_a(Hash)
      expect(projected.keys - PartyChannelHelpers::TABLE_MAP_KEYS).to be_empty
    end

    it "carries the width, the height and one entry per cell, empty while never seen (fog of war)" do
      expect(projected.slice("width", "height")).to eq("width" => 5, "height" => 3)
      expect(projected.fetch("cells").map(&:size)).to eq([ 5, 5, 5 ])
      expect(projected.fetch("cells").flatten.compact).to be_empty
    end

    it "never carries a model internal (id, party, timestamps)" do
      expect(projected.keys & PartyChannelHelpers::INTERNAL_KEYS).to be_empty
    end

    it "never carries an e-mail address of a member of the party" do
      payload = JSON.generate(projected)

      table[1..].each { |user| expect(payload).not_to include(user.email) }
      expect(payload).not_to include("email")
    end

    it "lists its fields explicitly (no as_json, to_json, serializable_hash or attributes on the model)" do
      forbid_bulk_serialization(map)

      expect { TableProjection.map_state(map) }.not_to raise_error
    end
  end

  describe "GmProjection.map_state (criterion 3: the complete map for the game master)" do
    subject(:projected) { deep_stringify(GmProjection.map_state(map)) }

    it "carries the grid, every cell kind and the start point" do
      expect(normalized_map(projected).slice(*PartyChannelHelpers::GM_MAP_KEYS)).to eq(
        "width" => 5, "height" => 3,
        "cells" => map.cells.map { |row| row.map(&:to_s) },
        "start_points" => [ [ 2, 1 ] ]
      )
    end

    it "keeps every cell kind of the map (wall, city, building, terrain, empty)" do
      expect(normalized_map(projected)["cells"].flatten.uniq).to match_array(MapState::CELL_KINDS.map(&:to_s))
    end

    it "never carries an e-mail address of a member of the party" do
      payload = JSON.generate(projected)

      table[1..].each { |user| expect(payload).not_to include(user.email) }
      expect(payload).not_to include("email")
    end

    it "lists its fields explicitly (no as_json, to_json, serializable_hash or attributes on the model)" do
      forbid_bulk_serialization(map)

      expect { GmProjection.map_state(map) }.not_to raise_error
    end
  end
end

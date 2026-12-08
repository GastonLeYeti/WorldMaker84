require "rails_helper"

# Acceptance (Trello ULioS5NQ), criterion 3: a map that has just been created
# (generated or empty grid) is unpublished. Contract at the top of
# spec/support/map_publication_helpers.rb. The generated map is built with
# MapGen::Generator directly, not through the saving route of another ticket.
RSpec.describe "Map publication state at creation", :map_publication, type: :model do
  let(:party) { create(:party) }

  describe "criterion 3: given a map that has just been created (generated or empty grid), " \
           "when its publication state is read, then it is unpublished" do
    it "stores a freshly generated map as unpublished" do
      result = MapGen::Generator.call(width: 12, height: 9, ambiance: "forest", cities: 1, density: 30, seed: 42)
      map = MapState.create!(party: party, width: 12, height: 9, cells: result.cells, start_points: result.start_points)

      expect(MapState.find(map.id).published?).to be(false)
      expect(MapState.find(map.id).published_at).to be_nil
    end

    it "stores a freshly created empty grid as unpublished" do
      map = MapState.create!(party: party, width: 6, height: 4,
                             cells: Array.new(4) { Array.new(6, "empty") }, start_points: [])

      expect(MapState.find(map.id).published?).to be(false)
    end

    it "keeps a new map unpublished even when the database row omits the publication column" do
      now = Time.current
      MapState.insert!({ party_id: party.id, width: 2, height: 1, cells: [ %w[empty empty] ], start_points: [],
                         created_at: now, updated_at: now })

      expect(MapState.find_by!(party_id: party.id).published?).to be(false)
    end

    it "is published once published_at is set" do
      map = create(:map_state, :published, party: party)

      expect(MapState.find(map.id).published?).to be(true)
    end
  end
end

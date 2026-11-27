# Explicit publication of the map: NULL means "not published" (the state of
# every map at creation); the game master sets it once to show the map to the
# players. Existing maps stay unpublished.
class AddPublishedAtToMapStates < ActiveRecord::Migration[8.1]
  def change
    add_column :map_states, :published_at, :datetime
  end
end

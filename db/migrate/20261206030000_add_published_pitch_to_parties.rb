class AddPublishedPitchToParties < ActiveRecord::Migration[8.1]
  def change
    # Published version of the pitch, read by the players: a frozen copy of the
    # draft (parties.pitch) taken when the game master publishes. NULL until the
    # first publication, never cleared afterwards. Same technical bound as the draft.
    add_column :parties, :published_pitch, :text
    # Time of the last publication (UTC); NULL when never published.
    add_column :parties, :pitch_published_at, :datetime
    add_check_constraint :parties, "char_length(published_pitch) <= 20000", name: "parties_published_pitch_max_length"
    add_check_constraint :parties, "(published_pitch IS NULL) = (pitch_published_at IS NULL)",
                         name: "parties_published_pitch_with_date"
  end
end

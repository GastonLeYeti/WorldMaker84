# Game master view of party data. Explicit allow-list, never a bulk
# serialization of the model.
class GmProjection
  MAP_KEYS = %i[width height cells start_points].freeze

  # Full map: grid, cell kinds and start point.
  def self.map_state(map)
    MAP_KEYS.index_with { |key| map.public_send(key) }
  end

  # Every pawn of the map, published or not: id, cell and label (name of the
  # character). Raw positions, no fog.
  def self.tokens(map)
    map.token_positions.includes(:character).order(:id).map do |pawn|
      { id: pawn.id, x: pawn.x, y: pawn.y, label: pawn.character.name }
    end
  end

  # Pitch data of the game master: his draft, the published version and its
  # date (nil when never published), and the publication state:
  # "never_published", "up_to_date" (the published version equals the draft)
  # or "draft_differs".
  def self.pitch(party)
    {
      draft: party.pitch,
      published_text: party.published_pitch,
      published_at: party.pitch_published_at&.utc&.iso8601,
      state: pitch_state(party)
    }
  end

  def self.pitch_state(party)
    return "never_published" unless party.pitch_published?

    party.published_pitch == party.pitch.to_s ? "up_to_date" : "draft_differs"
  end
  private_class_method :pitch_state
end

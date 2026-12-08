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
end

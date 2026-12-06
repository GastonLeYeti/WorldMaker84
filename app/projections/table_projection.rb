# Player view of party data. Explicit allow-list: nothing reserved to the game
# master. The fog of war joins the map state with a later ticket.
class TableProjection
  MAP_KEYS = %i[width height cells].freeze

  # Map seen by a player: grid and cell kinds. The start point is visible to
  # the game master only.
  def self.map_state(map)
    MAP_KEYS.index_with { |key| map.public_send(key) }
  end

  # Every pawn of a published map, seen by +viewer+ (the subscribing account):
  # id, cell, label (character name) and whether the pawn is the viewer's own.
  def self.tokens(map, viewer)
    map.token_positions.includes(:character).order(:id).map do |pawn|
      character = pawn.character
      { id: pawn.id, x: pawn.x, y: pawn.y, label: character.name, mine: character.user_id == viewer.id }
    end
  end

  # Pitch seen by a player: the published version only, never the draft of the
  # game master. Nil as long as the game master never published.
  def self.pitch(party)
    return nil unless party.pitch_published?

    { text: party.published_pitch, published_at: party.pitch_published_at.utc.iso8601 }
  end
end

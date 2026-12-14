# Player view of party data. Explicit allow-list: nothing reserved to the game
# master. The fog of war is applied here, by the server: a never seen cell has
# no kind and a pawn out of sight is not in the list.
class TableProjection
  # Map seen by a player: size, kind of every cell already seen (nil for a
  # never seen one) and the state of each cell ("unseen", "seen", "visible").
  # The start point is visible to the game master only. +visible+ is the set
  # of the cells currently visible, computed when not given.
  def self.map_state(map, visible: PartyVision.visible_cells(map))
    fog = PartyVision.fog_matrix(map, visible)
    cells = map.cells.each_with_index.map do |row, y|
      row.each_with_index.map { |kind, x| fog[y][x] == "unseen" ? nil : kind }
    end
    { width: map.width, height: map.height, cells: cells, fog: fog }
  end

  # Pawns of a published map standing on a visible cell, seen by +viewer+ (the
  # subscribing account): id, cell, label (character name) and whether the
  # pawn is the viewer's own.
  def self.tokens(map, viewer, visible: PartyVision.visible_cells(map))
    visible_pawns(map, visible).map do |pawn|
      character = pawn.character
      { id: pawn.id, x: pawn.x, y: pawn.y, label: character.name, mine: character.user_id == viewer.id }
    end
  end

  # Pawns of +map+ standing on a cell of +visible+, by id.
  def self.visible_pawns(map, visible)
    return [] if visible.empty?

    map.token_positions.includes(:character).order(:id).select { |pawn| visible.include?([ pawn.x, pawn.y ]) }
  end

  # Pitch seen by a player: the published version only, never the draft of the
  # game master. Nil as long as the game master never published.
  def self.pitch(party)
    return nil unless party.pitch_published?

    { text: party.published_pitch, published_at: party.pitch_published_at.utc.iso8601 }
  end
end

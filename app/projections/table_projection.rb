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

  # Creature instances standing on a currently visible cell: id, cell and
  # label only. An instance out of sight is not in the list, not even named.
  def self.creature_tokens(map, visible: PartyVision.visible_cells(map))
    return [] if visible.empty?

    map.creature_tokens.includes(:creature).order(:id).select { |token| visible.include?([ token.x, token.y ]) }
       .map { |token| { id: token.id, x: token.x, y: token.y, label: token.name } }
  end

  # Combat seen by the table: round and order (names, kind, current), the
  # creatures only while their cell is visible. +viewer+ gets under `me` the
  # hit points, state, actions and movement of his own participant; nil (a
  # broadcast to the whole table) has no `me`. Nil without combat.
  def self.combat(combat, viewer, visible: nil)
    return nil if combat.nil?

    participants = public_participants(combat, visible)
    state = { round: combat.round, participants: participants }
    own = viewer && combat.participants.includes(character: %i[race job]).find { |participant| participant.character&.user_id == viewer.id }
    own ? state.merge(me: me(own)) : state
  end

  # Order of the combat without anything private: names, kind and current
  # participant; a creature on a cell no player sees is left out.
  def self.public_participants(combat, visible = nil)
    participants = combat.participants.includes(character: :token_position, creature_token: :creature).to_a
    if participants.any?(&:creature_token_id)
      visible ||= PartyVision.visible_cells(combat.party.map_state) if combat.party.map_state
      visible ||= Set.new
    end
    participants.select { |participant| participant.character_id || visible.include?(participant.cell) }.map do |participant|
      { id: participant.id, name: participant.name, kind: participant.kind,
        current: participant.id == combat.current_participant_id }
    end
  end

  def self.me(participant)
    { participant_id: participant.id,
      hit_points: GmProjection.hit_points(participant.current_hit_points, participant.max_hit_points),
      actions: GmProjection.actions(participant), movement: GmProjection.movement(participant) }
  end
  private_class_method :me

  # Pitch seen by a player: the published version only, never the draft of the
  # game master. Nil as long as the game master never published.
  def self.pitch(party)
    return nil unless party.pitch_published?

    { text: party.published_pitch, published_at: party.pitch_published_at.utc.iso8601 }
  end
end

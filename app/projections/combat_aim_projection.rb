# Aim shown by a player, as the game master alone gets it: worked out on the
# real map (every wall, every pawn and creature, hidden or out of the fight).
# Never sent to a player nor to a screen.
class CombatAimProjection
  # +tactics+: CombatTactics of the participant on the game master's viewpoint.
  def self.call(participant, tactics, weapon, aim:, direction:)
    directional = Rules::AreaShapes.directional?(weapon.area_shape)
    cells = tactics.touched_cells(weapon, aim: aim, direction: direction)
    { participant_id: participant.id, weapon: { id: weapon.id, name: weapon.name, damage: weapon.damage },
      cell: directional ? nil : aim, direction: directional ? direction : nil,
      cells: cells, touched: touched(participant.combat, cells) }
  end

  def self.touched(combat, cells)
    map = combat.party.map_state
    fighting = combat.participants.index_by { |other| [ other.character_id, other.creature_token_id ] }
    pawns = map.token_positions.includes(:character).order(:id) + map.creature_tokens.includes(:creature).order(:id)
    pawns.select { |pawn| cells.include?([ pawn.x, pawn.y ]) }.map { |pawn| entry(pawn, fighting) }
  end

  def self.entry(pawn, fighting)
    character = pawn.character if pawn.is_a?(TokenPosition)
    ids = [ character&.id, (pawn.id unless character) ]
    { name: (character || pawn).name, participant_id: fighting[ids]&.id, character_id: ids[0], creature_token_id: ids[1] }
  end
  private_class_method :touched, :entry
end

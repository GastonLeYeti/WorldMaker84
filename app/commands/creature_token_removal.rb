# Removes a creature instance from the map. When it fights in the active
# combat it leaves it first (the turn passes on when it was current); its
# rows in ended combats go with it, they only served the order of a turn.
module CreatureTokenRemoval
  module_function

  def call(token)
    CreatureToken.transaction do
      active = token.combat_participants.joins(:combat).merge(Combat.active).first
      CombatEncounter.new(active.combat).remove(active) if active
      past = CombatParticipant.where(creature_token_id: token.id)
      Combat.where(current_participant_id: past.select(:id)).update_all(current_participant_id: nil)
      past.delete_all
      token.destroy!
    end
  end
end

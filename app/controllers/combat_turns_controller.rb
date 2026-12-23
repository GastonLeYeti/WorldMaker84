# Next turn of the active combat, game master only (a player gets a 404).
class CombatTurnsController < ApplicationController
  include PartyScoped
  include CombatScoped

  # POST /parties/:party_id/combat/next_turn
  def create
    combat = active_combat
    authorize combat, :next_turn?
    CombatEncounter.new(combat).next_turn
    answer_with_combat
  end
end

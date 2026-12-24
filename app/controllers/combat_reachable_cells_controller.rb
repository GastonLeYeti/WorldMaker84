# Cells the current participant may move to; during the placement phase, the
# cells where a player may place his own pawn (docs/combat.md).
class CombatReachableCellsController < ApplicationController
  include PartyScoped
  include CombatAiming

  LIMIT = 120

  limit_reads to: LIMIT, name: "combat-reachable-cells"

  # GET /parties/:party_id/combat/reachable_cells
  def show
    combat = active_combat
    participant = authorized_participant(combat.placement? ? own_participant(combat) : combat.current_participant)
    render json: { cells: tactics_of(participant).moves.keys }
  end

  private

  # The character of the player in the combat; nil for the game master, who
  # places everybody anywhere.
  def own_participant(combat)
    combat.participants.joins(:character).find_by(characters: { user_id: current_user.id }) unless game_master?
  end
end

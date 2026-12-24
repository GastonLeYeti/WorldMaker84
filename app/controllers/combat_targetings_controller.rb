# Range and possible targets of a weapon for the current participant.
class CombatTargetingsController < ApplicationController
  include PartyScoped
  include CombatAiming

  LIMIT = 120

  limit_reads to: LIMIT, name: "combat-targeting"

  # GET /parties/:party_id/combat/targeting?armory_id=
  def show
    participant = current_participant
    weapon = requested_weapon
    tactics = tactics_of(participant)
    render json: { range: weapon.combat_range, cells: tactics.cells_in_range(weapon), targets: tactics.targets(weapon).map(&:id) }
  end
end

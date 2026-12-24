# Cells and participants touched by an area weapon of the current participant.
# A blind aim is accepted as any other one: the answer never tells what an
# unknown cell holds, and the fog stays as it is.
class CombatAreasController < ApplicationController
  include PartyScoped
  include CombatAiming

  # Wide: the screen asks again each time the pointer rests on another cell.
  LIMIT = 600

  limit_reads to: LIMIT, name: "combat-area"

  # GET /parties/:party_id/combat/area?armory_id=&x=&y= or &direction=
  def show
    participant = current_participant
    weapon = requested_weapon
    return render_errors(I18n.t("combats.errors.not_an_area_weapon")) unless weapon.area?

    render json: known_effect(tactics_of(participant), weapon)
  end
end

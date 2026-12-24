# Cells and participants touched by an area weapon of the current participant.
# A blind aim is accepted as any other one: the answer never tells what an
# unknown cell holds, and the fog stays as it is.
class CombatAreasController < ApplicationController
  include PartyScoped
  include CombatAiming

  # GET /parties/:party_id/combat/area?armory_id=&x=&y= or &direction=
  def show
    participant = current_participant
    weapon = requested_weapon(participant)
    tactics = tactics_of(participant)
    cells = tactics.area_cells(weapon, aim: requested_aim, direction: params[:direction])
    render json: { cells: cells, touched: tactics.standing_on(cells).map(&:id) }
  end

  private

  def requested_aim
    aim = [ coordinate(params[:x]), coordinate(params[:y]) ]
    aim unless aim.any?(&:nil?)
  end
end

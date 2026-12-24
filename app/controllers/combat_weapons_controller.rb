# Weapons the member may choose for the current participant (docs/combat.md,
# « Choix de l'arme »).
class CombatWeaponsController < ApplicationController
  include PartyScoped
  include CombatAiming

  # GET /parties/:party_id/combat/weapons
  def show
    weapons = weapons_of(current_participant).all
    render json: { weapons: weapons.map { |weapon| CombatWeaponProjection.call(weapon) } }
  end
end

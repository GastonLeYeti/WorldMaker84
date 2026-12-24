# Weapons the member may use during the active combat, whoever is current
# (docs/combat.md, « Choix de l'arme, portée et cibles »).
class CombatWeaponsController < ApplicationController
  include PartyScoped
  include CombatAiming

  # GET /parties/:party_id/combat/weapons
  def show
    authorize active_combat, :show?
    render json: { weapons: weapons.all.map { |weapon| CombatWeaponProjection.call(weapon) } }
  end
end

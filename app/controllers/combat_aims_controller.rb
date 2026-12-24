# Aim the player of the current participant shows to the game master, who
# applies the damage by hand. The player gets back what he already knows; the
# game master alone gets the real effect, live. Nothing is stored. Limited per
# account, since every accepted aim is a message to the game master.
class CombatAimsController < ApplicationController
  include PartyScoped
  include CombatAiming

  LIMIT = 20

  rate_limit to: LIMIT, within: 1.minute, only: :create, name: "combat-aims",
             by: -> { current_user&.id || request.remote_ip },
             with: -> { render_errors(I18n.t("combats.errors.too_many_aims"), :too_many_requests) }

  # POST /parties/:party_id/combat/aim  { armory_id, x, y } or { armory_id, direction }
  def create
    participant = authorized_participant(active_combat.current_participant, :show_aim?)
    weapon = requested_weapon
    answer = known_effect(tactics_of(participant), weapon)
    CombatBroadcast.aim(party, CombatAimProjection.call(participant, real_tactics(participant), weapon, **requested_aim))
    render json: answer
  end

  private

  # The same attacker on the real map; its result never goes into the answer.
  def real_tactics(participant) = CombatTactics.new(participant, CombatViewpoint.new(party_map))
end

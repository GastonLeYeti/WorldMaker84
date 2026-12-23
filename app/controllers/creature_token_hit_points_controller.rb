# Current hit points of a creature instance, changed by the game master only
# (a player gets a 404). The instance is looked up through the policy scope
# AND inside the map of the party of the URL; the bestiary is never written.
class CreatureTokenHitPointsController < ApplicationController
  include PartyScoped
  include HitPointChanges

  # PATCH /parties/:party_id/creature_tokens/:id/hit_points  { change: damage|heal, amount }
  def update
    token = policy_scope(CreatureToken).where(map_state_id: party_scoped(MapState).select(:id)).find(params[:id])
    authorize token, :change_hit_points?
    apply_hit_point_change(token) do
      CombatBroadcast.broadcast(party, :gm, { event: CombatBroadcast::TOKENS_EVENT,
                                              creature_tokens: GmProjection.creature_tokens(token.map_state) })
    end
  end
end

# Order of tied participants, chosen by the game master only (a player gets a
# 404): the new order lists every participant and only swaps participants of
# a same tie, otherwise 422 and nothing changes.
class CombatOrdersController < ApplicationController
  include PartyScoped
  include CombatScoped

  # PATCH /parties/:party_id/combat/order  { participant_ids: [] }
  def update
    combat = active_combat
    authorize combat, :reorder?
    CombatEncounter.new(combat).reorder(Array(params[:participant_ids]))
    answer_with_combat
  end
end

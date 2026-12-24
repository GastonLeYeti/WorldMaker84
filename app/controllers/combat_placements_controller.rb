# End of the placement phase, game master only (a player gets a 404): round 1
# starts with the first participant, and everybody sees from the cell chosen.
class CombatPlacementsController < ApplicationController
  include PartyScoped
  include CombatScoped

  # DELETE /parties/:party_id/combat/placement
  def destroy
    combat = active_combat
    authorize combat, :close_placement?
    CombatEncounter.new(combat).close_placement
    PartyVision.recompute_party(party.id)
    answer_with_combat
  end
end

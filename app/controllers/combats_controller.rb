# Combat of a party. Read by every member through the projection of his role
# (the game master everything, a player the order, the names and his own
# values); started and ended by the game master only (a player gets a 404).
# The participants are characters with a pawn and creature instances of the
# map of the party of the URL; a record of another party is a 404.
class CombatsController < ApplicationController
  include PartyScoped
  include CombatScoped

  # GET /parties/:party_id/combat
  def show
    authorize Combat.new(party: party), :show?
    combat = Combat.active_for(party)
    projection = current_party_role == "gm" ? GmProjection.combat(combat) : TableProjection.combat(combat, current_user)
    render json: { combat: projection }
  end

  # POST /parties/:party_id/combat  { character_ids: [], creature_token_ids: [], placement: false }
  # With `placement` the combat opens on the placement phase.
  def create
    authorize Combat.new(party: party), :create?
    fighters = Array(params[:character_ids]).map { |id| character_fighter(id) } +
               Array(params[:creature_token_ids]).map { |id| creature_fighter(id) }
    placement = boolean(params.fetch(:placement, false))
    return render_errors(I18n.t("combats.errors.invalid_placement")) if placement == :invalid

    CombatEncounter.start(party, fighters.uniq, placement: placement)
    answer_with_combat(:created)
  end

  # DELETE /parties/:party_id/combat
  def destroy
    combat = active_combat
    authorize combat
    CombatEncounter.new(combat).finish
    CombatBroadcast.combat(party)
    # Out of a placement phase, the characters see from their own cell again.
    PartyVision.recompute_party(party.id) if combat.placement?
    head :no_content
  end
end

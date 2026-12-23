# Creature instances on the principal map, game master only (a player gets a
# 404). Mutations over HTTP with CSRF; an instance is looked up through the
# policy scope AND inside the map of the party of the URL, a creature inside
# the universe of the party (404 otherwise). The model checks the cell (grid,
# wall, pawn, other instance); a refusal changes and broadcasts nothing.
class CreatureTokensController < ApplicationController
  include PartyScoped
  include CombatResponses

  # POST /parties/:party_id/creature_tokens  { creature_id, x, y }
  # Only on the published map (422 before the publication).
  def create
    map = party_map
    token = CreatureToken.new(map_state: map, creature: Creature.where(universe_id: party.universe_id).find(params[:creature_id]))
    authorize token
    return render_errors(I18n.t("creature_tokens.errors.unpublished_map")) unless map.published?

    save(token, map, status: :created) { token.assign_attributes(x: coordinate(params[:x]), y: coordinate(params[:y])) }
  end

  # PATCH /parties/:party_id/creature_tokens/:id  { x, y }
  def update
    token = find_token
    authorize token
    save(token, token.map_state) { token.assign_attributes(x: coordinate(params[:x]), y: coordinate(params[:y])) }
  end

  # DELETE /parties/:party_id/creature_tokens/:id
  # Also leaves the active combat, the turn passing on when it was current.
  def destroy
    token = find_token
    authorize token
    map = token.map_state
    before = TableProjection.creature_tokens(map)
    CreatureTokenRemoval.call(token)
    CombatBroadcast.creature_tokens(map, before)
    CombatBroadcast.combat(party) if Combat.active_for(party)
    head :no_content
  rescue CombatEncounter::Refused => e
    render_errors(e.message)
  end

  private

  def find_token = policy_scope(CreatureToken).where(map_state_id: party_scoped(MapState).select(:id)).find(params[:id])

  # Applies the change given by the block and saves; the pawns and instances
  # of the map are serialized by its row lock.
  def save(token, map, status: :ok)
    before = TableProjection.creature_tokens(map)
    saved = map.with_lock do
      yield
      token.save
    end
    return render_errors(token.errors.full_messages) unless saved

    CombatBroadcast.creature_tokens(map, before)
    # A move can bring a fighting creature into sight or out of it.
    CombatBroadcast.combat(party) if Combat.active_for(party)
    render json: { creature_token: GmProjection.creature_tokens(map).find { |entry| entry[:id] == token.id } }, status: status
  rescue ActiveRecord::RecordNotUnique
    render_errors(I18n.t("activerecord.errors.models.creature_token.attributes.base.occupied"))
  end
end

# Memory of the fog of war of a party, switched on or off by its game master.
# Mutation over HTTP with CSRF; the map is the one of the party of the URL
# (404 when it has none) and MapStatePolicy#switch_fog_memory? reserves the
# action to the game master (a player gets the same 404). The history of the
# seen cells is never touched: switching the memory back on shows it again.
class FogMemoriesController < ApplicationController
  include PartyScoped

  BOOLEANS = { true => true, "true" => true, false => false, "false" => false }.freeze

  # PATCH /parties/:party_id/map/fog_memory  { fog_memory: true | false }
  def update
    map = party_scoped(MapState).first!
    authorize map, :switch_fog_memory?
    return render_invalid unless BOOLEANS.key?(params[:fog_memory])

    map.update!(fog_memory: BOOLEANS.fetch(params[:fog_memory]))
    PartyVision.recompute_and_broadcast(map)
    render json: { fog_memory: map.fog_memory }
  end

  private

  def render_invalid
    render json: { errors: [ "fog_memory : #{I18n.t('errors.messages.inclusion')}" ] }, status: :unprocessable_content
  end
end

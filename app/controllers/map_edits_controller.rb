# Edit of the cells and of the start point of the principal map of a party by
# its game master. Mutation over HTTP with CSRF; the party is loaded through the
# scope of PartyPolicy (404 for a stranger) and MapStatePolicy#update? reserves
# the action to its game master. Only the whitelisted parameters are read; the
# batch is all or nothing (MapEdit). The game master always receives the new
# state; the table only when the map is published (no start point for it).
class MapEditsController < ApplicationController
  include PartyScoped

  # PATCH /parties/:party_id/map
  def update
    map = party_scoped(MapState).first!
    authorize map, :update?

    edit = MapEdit.new(map, edit_params)
    if edit.call
      broadcast(map)
      render json: GmProjection.map_state(map)
    else
      render json: { errors: edit.errors }, status: :unprocessable_content
    end
  end

  private

  def edit_params
    params.permit(:width, :height, start_point: [], changes: %i[x y kind]).to_h.with_indifferent_access
  end

  def broadcast(map)
    ActionCable.server.broadcast(PartyChannel.stream_name(party.id, :gm),
                                 { event: "map_updated", map: GmProjection.map_state(map) })
    return unless map.published?

    ActionCable.server.broadcast(PartyChannel.stream_name(party.id, :table),
                                 { event: "map_updated", map: TableProjection.map_state(map) })
    TvScreenBroadcast.call(party.id) { TvProjection.map_payload(map).merge(event: "map_updated") }
    PartyVision.recompute_and_broadcast(map)
  end
end

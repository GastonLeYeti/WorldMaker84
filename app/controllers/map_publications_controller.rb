# Explicit publication of the map of a party by its game master. Mutation over
# HTTP with CSRF; the party is loaded through the scope of PartyPolicy (404 for
# a stranger) and MapStatePolicy#publish? reserves the action to its game
# master (a player gets the same 404). The publication date never comes from
# the request. Publishing an already published map changes and broadcasts
# nothing.
class MapPublicationsController < ApplicationController
  include PartyScoped

  # POST /parties/:party_id/map/publish
  def create
    map = party_scoped(MapState).first!
    authorize map, :publish?
    if map.publish!
      broadcast_publication(map)
      PartyVision.recompute_and_broadcast(map)
    end

    respond_to do |format|
      format.json { render json: { published_at: map.published_at.utc.iso8601 } }
      format.any { redirect_to DashboardController::PATH, notice: I18n.t("maps.publish.success") }
    end
  end

  private

  # Receive-only channel: the table is told, the players then get the map
  # through the projection of their role.
  def broadcast_publication(map)
    ActionCable.server.broadcast(PartyChannel.stream_name(party.id, :table),
                                 { event: "map_published", map: TableProjection.map_state(map) })
    TvScreenBroadcast.call(party.id) { TvProjection.map_payload(map).merge(event: "map_published") }
  end
end

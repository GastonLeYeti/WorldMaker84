# Move of a pawn. Mutation over HTTP with CSRF and Pundit; the pawn is looked
# up through the policy scope AND inside the map of the party of the URL (404
# otherwise). The game master moves any pawn, a player his own once the map is
# published (TokenPositionPolicy#update?, a denial is a 404). The cell is
# validated by the model (grid, wall, occupied); a refusal changes and
# broadcasts nothing. The role never comes from the request.
class TokenPositionsController < ApplicationController
  include PartyScoped

  # PATCH /parties/:party_id/token_positions/:id  { x, y }
  def update
    token = policy_scope(TokenPosition).where(map_state_id: party_map_ids).find(params[:id])
    authorize token
    return render_integer_error unless integer_coordinates?

    if token.update(x: Integer(params[:x].to_s, 10), y: Integer(params[:y].to_s, 10))
      broadcast_move(token)
      render json: move_message(token)
    else
      render json: { errors: token.errors.full_messages }, status: :unprocessable_content
    end
  rescue ActiveRecord::RecordNotUnique
    render json: { errors: [ I18n.t("activerecord.errors.models.token_position.attributes.base.occupied") ] },
           status: :unprocessable_content
  end

  private

  def party_map_ids = MapState.where(party_id: party.id).select(:id)

  def integer_coordinates?
    %i[x y].all? { |key| params[key].is_a?(Integer) || params[key].to_s.match?(/\A(0|[1-9]\d*)\z/) }
  end

  def render_integer_error
    render json: { errors: [ "x, y : #{I18n.t('errors.messages.not_an_integer')}" ] },
           status: :unprocessable_content
  end

  def move_message(token) = { event: "token_moved", token_id: token.id, x: token.x, y: token.y }

  # Raw position on the game master stream. The table and the screen get the
  # new fog (the vision may have changed) and, when the pawn stands on a visible
  # cell, its move; nothing about a pawn out of sight.
  def broadcast_move(token)
    ActionCable.server.broadcast(PartyChannel.stream_name(party.id, :gm), move_message(token))
    map = token.map_state
    return unless map.published?

    visible = PartyVision.refresh_history(map)
    broadcast_move_to_table(token, visible)
    PartyVision.broadcast_fog(map, visible)
  end

  def broadcast_move_to_table(token, visible)
    return unless visible.include?([ token.x, token.y ])

    ActionCable.server.broadcast(PartyChannel.stream_name(party.id, :table), move_message(token))
    TvScreenBroadcast.call(party.id) { TvProjection.token_moved(token, visible: visible) }
  end
end

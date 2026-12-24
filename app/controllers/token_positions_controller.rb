# Move of a pawn. Mutation over HTTP with CSRF and Pundit; the pawn is looked
# up through the policy scope AND inside the map of the party of the URL (404
# otherwise). The game master moves any pawn, a player his own once the map is
# published (TokenPositionPolicy#update?, a denial is a 404). The cell is
# validated by the model (grid, wall, occupied); a refusal changes and
# broadcasts nothing. During a combat a player moves only during the turn of
# his character, to a cell it reaches with the cells left, or during the
# placement phase around its start cell (CombatMovement). The role never comes
# from the request.
class TokenPositionsController < ApplicationController
  include PartyScoped

  # PATCH /parties/:party_id/token_positions/:id  { x, y }
  def update
    token = policy_scope(TokenPosition).where(map_state_id: party_map_ids).find(params[:id])
    authorize token
    return render_integer_error unless integer_coordinates?
    return render_hidden_cell if hidden_from_player?(token)

    fog_before = PartyVision.signature(token.map_state)
    combat_rule = CombatMovement.for(party, token, game_master: party.role_of(current_user) == "gm")
    if move(token, combat_rule)
      broadcast_move(token, fog_before)
      CombatBroadcast.game_master_only(party) if combat_rule
      render json: move_message(token).merge(combat_rule ? { movement: combat_rule.movement } : {})
    else
      render json: { errors: token.errors.full_messages }, status: :unprocessable_content
    end
  rescue CombatMovement::Refused => e
    render json: { errors: [ e.message ] }, status: :unprocessable_content
  rescue ActiveRecord::RecordNotUnique
    render json: { errors: [ I18n.t("activerecord.errors.models.token_position.attributes.base.occupied") ] },
           status: :unprocessable_content
  end

  private

  def party_map_ids = MapState.where(party_id: party.id).select(:id)

  # Saves the new cell, through the combat rule when one applies.
  def move(token, combat_rule)
    cell = [ Integer(params[:x].to_s, 10), Integer(params[:y].to_s, 10) ]
    return combat_rule.move_to(cell) { token.update(x: cell[0], y: cell[1]) } if combat_rule

    token.update(x: cell[0], y: cell[1]).tap { |moved| CombatMovement.moved_by_game_master(party, token) if moved }
  end

  def integer_coordinates?
    %i[x y].all? { |key| params[key].is_a?(Integer) || params[key].to_s.match?(/\A(0|[1-9]\d*)\z/) }
  end

  def render_integer_error
    render json: { errors: [ "x, y : #{I18n.t('errors.messages.not_an_integer')}" ] },
           status: :unprocessable_content
  end

  # A player may only move to a cell currently visible: the answer for any
  # other cell is one and the same whatever the cell holds (wall, hidden pawn,
  # free), so that no request betrays the hidden map. The game master is free.
  def hidden_from_player?(token)
    return false if party.role_of(current_user) == "gm"

    map = token.map_state
    x = Integer(params[:x].to_s, 10)
    y = Integer(params[:y].to_s, 10)
    # The size of the grid is no secret: a cell off the grid keeps its own error.
    return false unless x.between?(0, map.width - 1) && y.between?(0, map.height - 1)

    # What the table sees, plus the view of the moving pawn itself (what its
    # player would see once connected): no more than he is entitled to.
    allowed = PartyVision.visible_cells(map) | PartyVision.pawn_view(map, token)
    !allowed.include?([ x, y ])
  end

  def render_hidden_cell
    render json: { errors: [ I18n.t("token_positions.errors.cell_not_visible") ] }, status: :unprocessable_content
  end

  def move_message(token) = { event: "token_moved", token_id: token.id, x: token.x, y: token.y }

  # Raw position on the game master stream. The table and the screen get the
  # new fog (the vision may have changed) and, when the pawn stands on a visible
  # cell, its move; nothing about a pawn out of sight.
  def broadcast_move(token, fog_before)
    ActionCable.server.broadcast(PartyChannel.stream_name(party.id, :gm), move_message(token))
    map = token.map_state
    return unless map.published?

    visible = PartyVision.refresh_history(map)
    broadcast_move_to_table(token, visible)
    # Nothing is sent when what the table sees is unchanged: a hidden pawn that
    # moves leaves no trace, not even a message.
    PartyVision.broadcast_fog(map, visible) unless PartyVision.signature(map, visible) == fog_before
  end

  def broadcast_move_to_table(token, visible)
    return unless visible.include?([ token.x, token.y ])

    ActionCable.server.broadcast(PartyChannel.stream_name(party.id, :table), move_message(token))
    TvScreenBroadcast.call(party.id) { TvProjection.token_moved(token, visible: visible) }
  end
end

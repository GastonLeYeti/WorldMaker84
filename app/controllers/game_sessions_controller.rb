# Proposal, change and deletion of a session by the game master (JSON).
# Mutations over HTTP with CSRF. The party is loaded by PartyScoped (404 for a
# stranger); the session is looked up through the policy scope and the party of
# the URL; GameSessionPolicy reserves every action to the game master of this
# very party (a player gets the same 404). The party and the author never come
# from the request: only the fields of the allow-list are permitted.
class GameSessionsController < ApplicationController
  include PartyScoped

  before_action :load_game_session, only: %i[update destroy]

  # POST /parties/:party_id/game_sessions
  def create
    authorize GameSession.new(party: party), :create?
    game_session = GameSessionPlanning.propose(party: party, author: current_user, attributes: session_params)
    render_result(game_session, :created)
  end

  # PATCH /parties/:party_id/game_sessions/:id
  def update
    authorize @game_session, :update?
    render_result(GameSessionPlanning.change(game_session: @game_session, attributes: session_params), :ok)
  end

  # DELETE /parties/:party_id/game_sessions/:id
  def destroy
    authorize @game_session, :destroy?
    GameSessionPlanning.remove(game_session: @game_session)
    head :no_content
  end

  private

  def load_game_session
    @game_session = policy_scope(GameSession).merge(party_scoped(GameSession)).find(params[:id])
  end

  def session_params
    params.expect(game_session: GameSessionPlanning::ATTRIBUTES).to_h.symbolize_keys
  end

  def render_result(game_session, success_status)
    if game_session.errors.empty?
      render json: GameSessionProjection.call(game_session), status: success_status
    else
      render json: { error: game_session.errors.full_messages.to_sentence }, status: :unprocessable_content
    end
  end
end

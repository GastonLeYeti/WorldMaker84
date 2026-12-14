# Virtual roll of a member of the table. Mutation over HTTP with CSRF and
# Pundit; the party is the one of the URL (PartyScoped, 404 outside the
# table), the author is the signed-in account. The result is drawn by the dice
# engine only: any result, total or dice sent by the client is ignored. The
# roll is saved, then broadcast to the game master and to the table.
class DiceRollsController < ApplicationController
  include PartyScoped

  HISTORY_SIZE = 20
  RATE_LIMIT = 20

  # Both creation actions (virtual roll, physical entry) share one counter per
  # account: 20 rolls a minute. The refusal comes before any draw or save.
  rate_limit to: RATE_LIMIT, within: 1.minute, only: :create, scope: :dice_rolls,
             by: -> { current_user.id }, with: -> { render_rate_limited }

  # GET /parties/:party_id/dice_rolls
  # The latest rolls of the party, oldest first, as the broadcast events.
  def index
    authorize DiceRoll.new(party: party), :show?
    rolls = policy_scope(DiceRoll).where(party_id: party.id).includes(:user)
                                  .order(created_at: :desc, id: :desc).limit(HISTORY_SIZE).reverse
    render json: rolls.map { |roll| DiceRollProjection.call(roll) }
  end

  # POST /parties/:party_id/dice_rolls
  #   { composition: [{ sides, count }], modifier, advantage, advantage_sides }
  def create
    authorize DiceRoll.new(party: party), :create?
    roll = record(creation)
    event = DiceRollProjection.call(roll)
    broadcast(event)
    render json: event, status: :created
  rescue DiceRollCreation::Refused => e
    render json: { errors: e.messages }, status: :unprocessable_content
  end

  private

  def render_rate_limited
    render json: { errors: [ I18n.t("dice_roll_creation.errors.rate_limited") ] }, status: :too_many_requests
  end

  def creation = DiceRollCreation.new(party: party, user: current_user)

  def record(command) = command.virtual(roll_attributes)

  # Only the whitelisted fields; nested values keep their JSON type so that a
  # string or a float is refused by the validation, not coerced.
  def roll_attributes
    params.permit(:modifier, :advantage, :advantage_sides, composition: %i[sides count]).to_h
  end

  def broadcast(event)
    %i[gm table].each { |audience| ActionCable.server.broadcast(PartyChannel.stream_name(party.id, audience), event) }
    TvScreenBroadcast.call(party.id) { event }
  end
end

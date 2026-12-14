# Virtual roll of a member of the table. Mutation over HTTP with CSRF and
# Pundit; the party is the one of the URL (PartyScoped, 404 outside the
# table), the author is the signed-in account. The result is drawn by the dice
# engine only: any result, total or dice sent by the client is ignored. The
# roll is saved, then broadcast to the game master and to the table.
class DiceRollsController < ApplicationController
  include PartyScoped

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

  def creation = DiceRollCreation.new(party: party, user: current_user)

  def record(command) = command.virtual(roll_attributes)

  # Only the whitelisted fields; nested values keep their JSON type so that a
  # string or a float is refused by the validation, not coerced.
  def roll_attributes
    params.permit(:modifier, :advantage, :advantage_sides, composition: %i[sides count]).to_h
  end

  def broadcast(event)
    %i[gm table].each { |audience| ActionCable.server.broadcast(PartyChannel.stream_name(party.id, audience), event) }
  end
end

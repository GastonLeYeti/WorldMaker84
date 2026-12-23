# Receive-only personal combat stream of a player in a party: the combat seen
# by the table plus, under `me`, the hit points, state, actions and movement of
# his own participant, pushed whenever they may have changed (damage, healing,
# actions checked by the game master, new turn). Only a player of the party may
# subscribe (role read from PartyMembership); the game master already gets
# everything on his own stream. No action method and no initial state: the
# client reads GET /parties/:party_id/combat on subscription.
class PlayerCombatChannel < ApplicationCable::Channel
  def subscribed
    party_id = params[:party_id]
    return reject unless party_id.is_a?(String) || party_id.is_a?(Integer)

    membership = PartyMembership.find_by(user_id: current_user.id, party_id: party_id)
    return reject unless membership&.player?

    stream_from self.class.stream_name(membership.party_id, current_user.id)
  end

  def self.stream_name(party_id, user_id) = "party:#{party_id}:player:#{user_id}"
end

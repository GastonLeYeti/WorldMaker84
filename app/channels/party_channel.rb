# Receive-only channel of a party, for its members (ADR-05 stream names). The
# game master streams from "party:<id>:gm", a player from "party:<id>:table"
# only, so what is meant for the game master never reaches a player. The role
# is read from PartyMembership. On subscription the initial state of the map is
# transmitted to the subscriber alone, through the projection of its role.
# No action method: a client cannot make the server do or broadcast anything.
class PartyChannel < ApplicationCable::Channel
  def subscribed
    membership = find_membership
    return reject if membership.nil?

    party = membership.party
    stream_from self.class.stream_name(party.id, membership.gm? ? :gm : :table)
    transmit(initial_state(membership))
  end

  def self.stream_name(party_id, audience) = "party:#{party_id}:#{audience}"

  private

  # Membership of the account in the requested party, nil when none.
  def find_membership
    party_id = params[:party_id]
    return nil unless party_id.is_a?(String) || party_id.is_a?(Integer)

    PartyMembership.includes(:party).find_by(user_id: current_user.id, party_id: party_id)
  end

  # Map and pawns when the map is served to the subscriber, else the map key
  # alone (nil): no pawn key at all, not even an empty list.
  def initial_state(membership)
    map = MapState.find_by(party_id: membership.party_id)
    state = { event: "initial_state", map: nil }
    return state if map.nil? || !(membership.gm? || map.published?)

    state.merge(map: projection_for(membership).map_state(map), tokens: tokens_for(membership, map))
  end

  def projection_for(membership) = membership.gm? ? GmProjection : TableProjection

  def tokens_for(membership, map)
    membership.gm? ? GmProjection.tokens(map) : TableProjection.tokens(map, current_user)
  end
end

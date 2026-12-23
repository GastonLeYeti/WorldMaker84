# Receive-only channel of a party, for its members (ADR-05 stream names). The
# game master streams from "party:<id>:gm", a player from "party:<id>:table"
# only, so what is meant for the game master never reaches a player. The role
# is read from PartyMembership. On subscription the initial state of the map is
# transmitted to the subscriber alone, through the projection of its role.
# No action method: a client cannot make the server do or broadcast anything.
class PartyChannel < ApplicationCable::Channel
  # Server-side timer: keeps the presence row of this subscription alive.
  periodically :refresh_presence, every: PartyPresence::TOUCH_EVERY

  def subscribed
    membership = find_membership
    return reject if membership.nil?

    party = membership.party
    stream_from self.class.stream_name(party.id, membership.gm? ? :gm : :table)
    @presence = { party_id: party.id, kind: "party", user_id: current_user.id }
    @presence_key = PartyPresence.register(**@presence)
    transmit(initial_state(membership))
  end

  def unsubscribed
    PartyPresence.unregister(@presence_key) if @presence_key
  end

  def self.stream_name(party_id, audience) = "party:#{party_id}:#{audience}"

  private

  def refresh_presence
    PartyPresence.touch(@presence_key, **@presence) if @presence_key
  end

  # Membership of the account in the requested party, nil when none.
  def find_membership
    party_id = params[:party_id]
    return nil unless party_id.is_a?(String) || party_id.is_a?(Integer)

    PartyMembership.includes(:party).find_by(user_id: current_user.id, party_id: party_id)
  end

  # Map and pawns when the map is served to the subscriber, else the map key
  # alone (nil): no pawn key at all, not even an empty list. The creature
  # instances seen by the subscriber and the active combat (projection of the
  # role) are added only when there are some.
  def initial_state(membership)
    map = MapState.find_by(party_id: membership.party_id)
    state = { event: "initial_state", map: nil, presence: PartyPresence.snapshot(membership.party_id, membership.gm? ? :gm : :table) }
    state.merge!(combat_of(membership))
    return state if map.nil? || !(membership.gm? || map.published?)

    state.merge(membership.gm? ? gm_map(map, membership.party) : table_map(map)).reject { |key, value| key == :creature_tokens && value.empty? }
  end

  # { combat: projection of the role } during a combat, {} otherwise.
  def combat_of(membership)
    combat = Combat.active_for(membership.party)
    return {} if combat.nil?

    { combat: membership.gm? ? GmProjection.combat(combat) : TableProjection.combat(combat, current_user) }
  end

  # The map, the pawns, the creature instances and the settings of the fog
  # (memory, breakdown of the vision radius of every character): reserved to
  # the game master.
  def gm_map(map, party)
    { map: GmProjection.map_state(map), tokens: GmProjection.tokens(map), creature_tokens: GmProjection.creature_tokens(map),
      fog_memory: map.fog_memory, vision: GmProjection.vision(party) }
  end

  # The fog is computed once for the map, the pawns and the instances seen by the player.
  def table_map(map)
    visible = PartyVision.visible_cells(map)
    { map: TableProjection.map_state(map, visible: visible), tokens: TableProjection.tokens(map, current_user, visible: visible),
      creature_tokens: TableProjection.creature_tokens(map, visible: visible) }
  end
end

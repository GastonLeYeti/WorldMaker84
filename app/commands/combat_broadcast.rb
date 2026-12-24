# Real-time announcements of the combat and of the creature instances, on the
# receive-only streams: the game master gets his full projection, the table
# and the screen theirs (order and names only, visible creatures only), each
# player fighting his own values on his personal stream.
module CombatBroadcast
  EVENT = "combat_updated".freeze
  AIM_EVENT = "aim_shown".freeze
  TOKENS_EVENT = "creature_tokens_updated".freeze

  module_function

  # State of the active combat of +party+ (nil once ended) to the three audiences.
  def combat(party)
    combat = Combat.active_for(party)
    visible = combat ? PartyVision.visible_cells(party.map_state) : Set.new
    broadcast(party, :gm, { event: EVENT, combat: GmProjection.combat(combat) })
    broadcast(party, :table, { event: EVENT, combat: TableProjection.combat(combat, nil, visible: visible) })
    TvScreenBroadcast.call(party.id) { { event: EVENT, initiative: TvProjection.initiative(combat, visible: visible) } }
    personal(combat, visible)
  end

  # Change that only the game master sees (hit points, action economy,
  # movement): the order shown to the table and to the screen is unchanged.
  # Each player concerned still gets his own values on his personal stream.
  def game_master_only(party)
    combat = Combat.active_for(party)
    broadcast(party, :gm, { event: EVENT, combat: GmProjection.combat(combat) })
    personal(combat) if combat
  end

  # The aim shown by a player, to the game master only: neither the table nor
  # the screen ever learns that somebody aims.
  def aim(party, aim)
    broadcast(party, :gm, { event: AIM_EVENT, aim: aim })
  end

  # To every player of the party, on his personal stream only: the table
  # projection with his own `me` while his character fights, without `me`
  # once it left the combat (so that no stale values stay on his screen).
  def personal(combat, visible = nil)
    return if combat.nil?

    owners = User.where(id: PartyMembership.player.where(party_id: combat.party_id).select(:user_id))
    owners.each do |owner|
      ActionCable.server.broadcast(PlayerCombatChannel.stream_name(combat.party_id, owner.id),
                                   { event: EVENT, combat: TableProjection.combat(combat, owner, visible: visible) })
    end
  end

  # The game master's new state of the instances; the table and the screen
  # only when what they see changed (+visible_before+: their list before the
  # change), so that nothing betrays an instance out of sight.
  def creature_tokens(map, visible_before)
    broadcast(map.party, :gm, { event: TOKENS_EVENT, creature_tokens: GmProjection.creature_tokens(map) })
    return unless map.published?

    visible_now = TableProjection.creature_tokens(map)
    return if visible_now == visible_before

    broadcast(map.party, :table, { event: TOKENS_EVENT, creature_tokens: visible_now })
    TvScreenBroadcast.call(map.party_id) { { event: TOKENS_EVENT, creature_tokens: visible_now } }
  end

  def broadcast(party, audience, message)
    ActionCable.server.broadcast(PartyChannel.stream_name(party.id, audience), message)
  end
end

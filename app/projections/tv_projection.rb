# What a TV screen receives: an explicit allow-list built on the table
# projections. A screen has no account, so nothing reserved to the game master
# (start point, draft map, hit points, state, Defense, verdict) and nothing
# about an account (e-mail, id) ever goes through here. A pawn is exactly its
# id, its cell and the name of its character.
class TvProjection
  HISTORY_SIZE = 10
  MODE = "exploration".freeze
  COMBAT_MODE = "combat".freeze

  # Message transmitted to a screen alone when it subscribes. `map` and
  # `tokens` exist only while the map is published. The mode is "combat"
  # while a combat is active.
  def self.initial_state(party)
    combat = Combat.active_for(party)
    state = { event: "initial_state", party: { name: party.name, mode: combat ? COMBAT_MODE : MODE } }
    map = party.map_state
    state.merge!(map_payload(map)) if map&.published?
    state.merge(rolls: rolls(party), initiative: initiative(combat))
  end

  # Map and pawns, as sent on publication and on every edit of a published map.
  def self.map_payload(map)
    visible = PartyVision.visible_cells(map)
    { map: TableProjection.map_state(map, visible: visible), tokens: tokens(map, visible: visible),
      creature_tokens: creature_tokens(map, visible: visible) }
  end

  # The creature instances standing on a visible cell, as the table sees them.
  def self.creature_tokens(map, visible: PartyVision.visible_cells(map))
    TableProjection.creature_tokens(map, visible: visible)
  end

  # Initiative band of the screen: round and order (names, kind, current),
  # visible creatures only; nothing private. Nil without active combat.
  def self.initiative(combat, visible: nil)
    return nil if combat.nil? || !combat.active?

    { round: combat.round, participants: TableProjection.public_participants(combat, visible) }
  end

  # The pawns standing on a visible cell: the screen sees what a player sees.
  def self.tokens(map, visible: PartyVision.visible_cells(map))
    TableProjection.visible_pawns(map, visible).map do |pawn|
      { id: pawn.id, x: pawn.x, y: pawn.y, label: pawn.character.name }
    end
  end

  # Nil when the pawn does not stand on a visible cell (nothing to tell).
  def self.token_moved(token, visible: PartyVision.visible_cells(token.map_state))
    return nil unless visible.include?([ token.x, token.y ])

    { event: "token_moved", token_id: token.id, x: token.x, y: token.y }
  end

  # The latest rolls of the party, oldest first.
  def self.rolls(party)
    DiceRoll.where(party_id: party.id).includes(:user).order(created_at: :desc, id: :desc).limit(HISTORY_SIZE).reverse
         .map { |roll| DiceRollProjection.call(roll) }
  end
end

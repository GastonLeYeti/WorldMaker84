# What a TV screen receives: an explicit allow-list built on the table
# projections. A screen has no account, so nothing reserved to the game master
# (start point, draft map, hit points, state, Defense, verdict) and nothing
# about an account (e-mail, id) ever goes through here. A pawn is exactly its
# id, its cell and the name of its character.
class TvProjection
  HISTORY_SIZE = 10
  MODE = "exploration".freeze

  # Message transmitted to a screen alone when it subscribes. `map` and
  # `tokens` exist only while the map is published.
  def self.initial_state(party)
    state = { event: "initial_state", party: { name: party.name, mode: MODE } }
    map = party.map_state
    state.merge!(map_payload(map)) if map&.published?
    state.merge(rolls: rolls(party))
  end

  # Map and pawns, as sent on publication and on every edit of a published map.
  def self.map_payload(map)
    { map: TableProjection.map_state(map), tokens: tokens(map) }
  end

  def self.tokens(map)
    map.token_positions.includes(:character).order(:id).map do |pawn|
      { id: pawn.id, x: pawn.x, y: pawn.y, label: pawn.character.name }
    end
  end

  def self.token_moved(token)
    { event: "token_moved", token_id: token.id, x: token.x, y: token.y }
  end

  # The latest rolls of the party, oldest first.
  def self.rolls(party)
    DiceRoll.where(party_id: party.id).includes(:user).order(created_at: :desc, id: :desc).limit(HISTORY_SIZE).reverse
         .map { |roll| DiceRollProjection.call(roll) }
  end
end

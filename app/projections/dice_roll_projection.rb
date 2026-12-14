# Explicit allow-list of the fields of a dice roll sent to the client (HTTP
# answer and broadcast event). The author is named by his pseudo only: never an
# e-mail address, a readable identifier or an internal id of the account.
class DiceRollProjection
  def self.call(roll)
    { event: "dice_rolled",
      id: roll.id,
      mode: roll.mode,
      author: roll.user.pseudo,
      composition: roll.composition,
      modifier: roll.modifier,
      advantage: roll.advantage,
      advantage_sides: roll.advantage_sides,
      dice: roll.dice,
      total: roll.total,
      critical: Rules::MixedRoll.critical(roll.dice),
      created_at: roll.created_at.utc.iso8601 }
  end
end

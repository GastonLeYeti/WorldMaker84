# Helpers for the DiceRoll specs. Models are only referenced inside methods so
# that an absent model makes the examples fail (feature absent) instead of
# breaking the suite load.
module DiceRollHelpers
  def party_with_gm
    party = create(:party)
    gm = create(:user)
    create(:party_membership, :game_master, party: party, user: gm)
    [ party, gm ]
  end

  def add_player(party)
    create(:party_membership, :player, party: party).user
  end

  # One entry of the `dice` column.
  def die(sides, value, kept: true) = { "sides" => sides, "value" => value, "kept" => kept }

  def group(sides, count) = { "sides" => sides, "count" => count }

  # Attributes of a valid roll, overridable key by key. Defaults: one d20 at 14.
  def roll_attributes(party:, user:, **overrides)
    { party: party, user: user, mode: "virtual", composition: [ group(20, 1) ], modifier: 0,
      advantage: "none", advantage_sides: nil, dice: [ die(20, 14) ], total: 14 }.merge(overrides)
  end

  # True when the roll is refused by validation (or by the enum guard) and
  # nothing is written.
  def refused_without_writing?(attributes)
    before = DiceRoll.count
    saved = begin
      DiceRoll.new(attributes).save
    rescue ActiveRecord::RecordInvalid, ActiveRecord::RecordNotSaved, ArgumentError
      false
    end
    !saved && DiceRoll.count == before
  end

  # True when the roll is accepted and written.
  def accepted?(attributes) = DiceRoll.new(attributes).save && DiceRoll.exists?
end

RSpec.configure do |config|
  config.include DiceRollHelpers, type: :dice_roll_model
  config.include ActiveSupport::Testing::TimeHelpers, type: :dice_roll_model
  config.include ActiveSupport::Testing::TimeHelpers, :dice_roll_action
end

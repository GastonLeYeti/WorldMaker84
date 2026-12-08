module Rules
  # Rolls n dice of one supported type and adds a signed integer modifier.
  #
  #   Rules::Dice.roll(count: 3, sides: 6, modifier: 2, rng: SecureRandom)
  #   # => #<data Rules::Dice::Result dice=[1, 5, 6], modifier=2, total=14>
  #
  # Pure Ruby: no database, randomness only through the injected rng (the Rng
  # port, see ADR-06), so a fixed seed gives a reproducible roll.
  module Dice
    SUPPORTED_SIDES = [ 4, 6, 8, 10, 12, 20 ].freeze
    # Game rule: at most this many dice in a single roll (virtual or physical).
    # Single source of truth, reused by the roll endpoint.
    MAX_DICE_PER_ROLL = 10

    # Every die drawn, the modifier and the total (sum of the dice + modifier).
    Result = Data.define(:dice, :modifier, :total)

    module_function

    # Validates the whole request first, then draws `count` dice uniformly in
    # 1..sides.
    def roll(count:, sides:, rng:, modifier: 0)
      validate!(count, sides, modifier, rng)
      dice = Array.new(count) { rng.rand(1..sides) }
      Result.new(dice: dice.freeze, modifier: modifier, total: dice.sum + modifier)
    end

    # Rejects the request before any draw or allocation: unknown die type,
    # non-positive or non-integer count, count above MAX_DICE_PER_ROLL,
    # non-integer modifier, or a random source without #rand.
    def validate!(count, sides, modifier, rng)
      unless sides.is_a?(Integer) && SUPPORTED_SIDES.include?(sides)
        raise ArgumentError, "unsupported die d#{sides}, expected one of #{SUPPORTED_SIDES.map { |s| "d#{s}" }.join(', ')}"
      end
      unless count.is_a?(Integer) && count.positive?
        raise ArgumentError, "number of dice must be a positive Integer, got #{count.inspect}"
      end
      if count > MAX_DICE_PER_ROLL
        raise ArgumentError, "at most #{MAX_DICE_PER_ROLL} dice per roll, got #{count}"
      end

      Input.modifier!(modifier)
      Input.rng!(rng)
    end
    private_class_method :validate!
  end
end

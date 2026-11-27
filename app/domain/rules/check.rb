module Rules
  # The d20 check: d20 + modifier, with advantage (two d20, keep the best) or
  # disadvantage (two d20, keep the worst). Both together cancel out into a
  # plain check with a single d20.
  #
  #   Rules::Check.roll(modifier: 3, advantage: true, rng: SecureRandom)
  #   # => #<data Rules::Check::Result dice=[4, 17], kept=17, modifier=3, total=20>
  #
  # Pure Ruby, randomness only through the injected rng (ADR-06).
  module Check
    SIDES = 20

    # Every d20 drawn (both stay visible), the kept d20, the modifier and the
    # total (kept + modifier).
    Result = Data.define(:dice, :kept, :modifier, :total)

    module_function

    # Validates the request, draws one or two d20 and keeps the right one.
    def roll(rng:, modifier: 0, advantage: false, disadvantage: false)
      Input.modifier!(modifier)
      mode = mode_for(Input.flag!(:advantage, advantage), Input.flag!(:disadvantage, disadvantage))
      dice = Dice.roll(count: mode == :plain ? 1 : 2, sides: SIDES, rng: rng).dice
      kept = mode == :disadvantage ? dice.min : dice.max
      Result.new(dice: dice, kept: kept, modifier: modifier, total: kept + modifier)
    end

    # :advantage, :disadvantage, or :plain when neither or both are requested.
    def mode_for(advantage, disadvantage)
      return :plain if advantage == disadvantage

      advantage ? :advantage : :disadvantage
    end
    private_class_method :mode_for
  end
end

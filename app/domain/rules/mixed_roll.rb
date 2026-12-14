module Rules
  # Rolls a mixed composition (for example 1d20 + 2d6) with an optional
  # advantage or disadvantage on ONE die of a chosen type: that die is thrown
  # twice, the best (advantage) or the worst (disadvantage) is kept. The second
  # throw counts in the cap of Rules::Dice::MAX_DICE_PER_ROLL.
  #
  # Pure Ruby: the whole request is validated before the first draw, randomness
  # only comes through the injected rng. Dice are drawn in composition order,
  # the second throw right after the group holding the advantaged die.
  module MixedRoll
    ADVANTAGES = %w[none advantage disadvantage].freeze

    # Raised before any draw; `code` is a stable symbol the caller translates.
    class Invalid < ArgumentError
      attr_reader :code

      def initialize(code)
        @code = code
        super("invalid roll: #{code}")
      end
    end

    # dice: [{ "sides", "value", "kept" }], total: kept dice + modifier,
    # critical: "success", "failure" or nil (see .critical).
    Result = Data.define(:dice, :modifier, :total, :critical)

    module_function

    # composition: [{ "sides" => 6, "count" => 2 }, ...] (string keys).
    def roll(composition:, rng:, modifier: 0, advantage: "none", advantage_sides: nil)
      validate!(composition, modifier, advantage, advantage_sides)
      dice = draw_all(composition, advantage, advantage_sides, rng)
      Result.new(dice: dice, modifier: modifier, total: total_of(dice, modifier), critical: critical(dice))
    end

    # Sum of the kept dice plus the modifier.
    def total_of(dice, modifier) = dice.select { |die| die["kept"] }.sum { |die| die["value"] } + modifier

    # Natural 20 (success) or natural 1 (failure) on the kept d20, when the roll
    # holds exactly one kept d20; nil otherwise.
    def critical(dice)
      kept = dice.select { |die| die["kept"] && die["sides"] == 20 }
      return nil unless kept.one?

      { 20 => "success", 1 => "failure" }[kept.first["value"]]
    end

    # Number of dice thrown, the second throw of an advantage included.
    def thrown_count(composition, advantage)
      composition.sum { |group| group["count"] } + (advantage == "none" ? 0 : 1)
    end

    def validate!(composition, modifier, advantage, advantage_sides)
      raise Invalid, :composition unless well_formed?(composition)
      raise Invalid, :modifier unless modifier.is_a?(Integer)
      raise Invalid, :advantage unless ADVANTAGES.include?(advantage)
      raise Invalid, :advantage_sides unless advantage_sides_valid?(composition, advantage, advantage_sides)
      raise Invalid, :too_many_dice if thrown_count(composition, advantage) > Dice::MAX_DICE_PER_ROLL
    end
    private_class_method :validate!

    # Every group is a supported die type with a positive count. Counts are
    # summed with the cap in mind so a huge count is refused without allocation.
    def well_formed?(composition)
      composition.is_a?(Array) && composition.any? && composition.all? { |group| well_formed_group?(group) }
    end
    private_class_method :well_formed?

    def well_formed_group?(group)
      group.is_a?(Hash) && Dice::SUPPORTED_SIDES.include?(group["sides"]) &&
        group["count"].is_a?(Integer) && group["count"].positive?
    end
    private_class_method :well_formed_group?

    # No advantage: no die type. Otherwise the type must be in the composition.
    def advantage_sides_valid?(composition, advantage, advantage_sides)
      return advantage_sides.nil? if advantage == "none"

      composition.any? { |group| group["sides"] == advantage_sides }
    end
    private_class_method :advantage_sides_valid?

    # Dice drawn in composition order; the group of the advantage type (the
    # first one) is followed by the second throw of its first die.
    def draw_all(composition, advantage, advantage_sides, rng)
      paired = composition.index { |group| group["sides"] == advantage_sides } if advantage != "none"
      composition.each_with_index.flat_map do |group, index|
        dice = draw(group["count"], group["sides"], rng).map { |value| die(group["sides"], value, true) }
        index == paired ? settle_pair(dice, advantage, rng) : dice
      end
    end
    private_class_method :draw_all

    def draw(count, sides, rng) = Dice.roll(count: count, sides: sides, rng: rng).dice

    def die(sides, value, kept) = { "sides" => sides, "value" => value, "kept" => kept }

    # Throws the second die and keeps the better (advantage) or worse
    # (disadvantage) of the pair; on a tie the first die stays.
    def settle_pair(dice, advantage, rng)
      first = dice.first
      second = die(first["sides"], draw(1, first["sides"], rng).first, true)
      second_wins = advantage == "advantage" ? second["value"] > first["value"] : second["value"] < first["value"]
      (second_wins ? first : second)["kept"] = false
      dice + [ second ]
    end
    private_class_method :settle_pair
  end
end

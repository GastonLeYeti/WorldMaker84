module Rules
  # Current hit points during play: a change is applied within 0..max, and the
  # state shown to the game master and to the player concerned is derived from
  # the ratio to the maximum (docs/combat.md, "États de PV").
  #
  #   Rules::HitPoints.apply(current: 20, max: 20, delta: -7) # => 13
  #   Rules::HitPoints.state(current: 5, max: 20)             # => "critical"
  #
  # Pure Ruby, no database.
  module HitPoints
    module_function

    # +current+ changed by +delta+ (negative for damage), bounded to 0..max.
    def apply(current:, max:, delta:)
      (current + delta).clamp(0, [ max, 0 ].max)
    end

    # nil above half of the maximum, "wounded" at 50 % or less, "critical" at
    # 25 % or less, "down" at 0. Compared on integers: 4 * current <= max is
    # current <= 25 % of max.
    def state(current:, max:)
      return "down" if current <= 0
      return "critical" if current * 4 <= max
      return "wounded" if current * 2 <= max

      nil
    end
  end
end

module Rules
  # Guards shared by every roll of the rules engine. Each check raises
  # ArgumentError before any die is drawn, so a rejected request never consumes
  # randomness.
  module Input
    module_function

    # A modifier is a signed Integer; floats (even 2.0), rationals, strings and
    # nil are rejected.
    def modifier!(modifier)
      return modifier if modifier.is_a?(Integer)

      raise ArgumentError, "modifier must be an Integer, got #{modifier.inspect}"
    end

    # A flag is strictly true or false, so a stray truthy value never turns on
    # advantage or disadvantage by accident.
    def flag!(name, value)
      return value if [ true, false ].include?(value)

      raise ArgumentError, "#{name} must be true or false, got #{value.inspect}"
    end

    # The random source is the Rng port: anything answering #rand like Random
    # or SecureRandom.
    def rng!(rng)
      return rng if rng.respond_to?(:rand)

      raise ArgumentError, "rng must answer #rand, got #{rng.inspect}"
    end
  end
end

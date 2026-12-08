module Rules
  # The initiative roll of a combat: each participant rolls d20 + Dexterity
  # modifier, and the turn order follows the totals from highest to lowest.
  # Equal totals are broken by the highest Dexterity score (no re-roll); when
  # the Dexterity scores are equal too, the participants are flagged as tied
  # and the game master orders them (their relative output order means nothing).
  #
  #   Rules::Initiative.roll(
  #     participants: [ { id: 1, dexterity: 14, dexterity_modifier: 2 } ],
  #     rng: SecureRandom
  #   )
  #   # => [#<data Rules::Initiative::Entry id=1, d20=11, modifier=2, total=13, tied_with=[]>]
  #
  # Pure Ruby, randomness only through the injected rng (ADR-06). Exactly one
  # d20 is drawn per participant, in input order.
  module Initiative
    REQUIRED_KEYS = %i[id dexterity dexterity_modifier].freeze

    # One participant's place in the order: the d20 drawn, the Dexterity
    # modifier, the total, and the ids of the participants it is tied with
    # (same total and same Dexterity score), [] when its place is definite.
    Entry = Data.define(:id, :d20, :modifier, :total, :tied_with)

    module_function

    # Validates every participant before any draw, rolls one d20 each and
    # returns the entries ordered from first to last to act.
    def roll(participants:, rng:)
      validate!(participants, rng)
      rolls = participants.map { |participant| roll_one(participant, rng) }
      order(rolls).map { |rolled| entry_for(rolled, rolls) }
    end

    # Rejects a malformed request: not an Array, a participant missing a key,
    # a non-Integer Dexterity score or modifier, duplicate ids, or a random
    # source without #rand.
    def validate!(participants, rng)
      raise ArgumentError, "participants must be an Array, got #{participants.inspect}" unless participants.is_a?(Array)

      participants.each { |participant| validate_participant!(participant) }
      ids = participants.map { |participant| participant[:id] }
      raise ArgumentError, "participant ids must be unique, got #{ids.inspect}" unless ids.uniq.size == ids.size

      Input.rng!(rng)
    end
    private_class_method :validate!

    # A participant is a Hash carrying an id, an Integer Dexterity score and
    # an Integer Dexterity modifier.
    def validate_participant!(participant)
      unless participant.is_a?(Hash) && REQUIRED_KEYS.all? { |key| participant.key?(key) }
        raise ArgumentError, "participant must be a Hash with #{REQUIRED_KEYS.join(', ')}, got #{participant.inspect}"
      end
      unless participant[:dexterity].is_a?(Integer)
        raise ArgumentError, "dexterity must be an Integer, got #{participant[:dexterity].inspect}"
      end

      Input.modifier!(participant[:dexterity_modifier])
    end
    private_class_method :validate_participant!

    # Draws the participant's d20 through the dice engine.
    def roll_one(participant, rng)
      check = Check.roll(modifier: participant[:dexterity_modifier], rng: rng)
      { participant: participant, d20: check.kept, total: check.total }
    end
    private_class_method :roll_one

    # Highest total first, then highest Dexterity score; input order is kept
    # between tied participants only to make the output deterministic.
    def order(rolls)
      rolls.each_with_index
           .sort_by { |rolled, index| [ -rolled[:total], -rolled[:participant][:dexterity], index ] }
           .map(&:first)
    end
    private_class_method :order

    # Builds the entry of one roll, listing the other rolls sharing its total
    # and Dexterity score.
    def entry_for(rolled, rolls)
      participant = rolled[:participant]
      Entry.new(
        id: participant[:id],
        d20: rolled[:d20],
        modifier: participant[:dexterity_modifier],
        total: rolled[:total],
        tied_with: tied_ids(rolled, rolls).freeze
      )
    end
    private_class_method :entry_for

    # Ids of the other participants with the same total and Dexterity score.
    def tied_ids(rolled, rolls)
      rolls.filter_map do |other|
        next if other.equal?(rolled)
        next unless other[:total] == rolled[:total] && other[:participant][:dexterity] == rolled[:participant][:dexterity]

        other[:participant][:id]
      end
    end
    private_class_method :tied_ids
  end
end

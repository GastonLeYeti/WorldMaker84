# Commands of the combat of a party, run for its game master (callers
# authorize first): start, add or remove a participant, next turn, reorder a
# tie, end. Every command works on the locked combat row, so two concurrent
# requests never interleave. A refusal raises Refused with a French message and
# writes nothing.
class CombatEncounter
  # Refusal of a command; the message is shown as is.
  class Refused < StandardError; end

  # A fighter about to join: a Character or a CreatureToken of the party.
  def self.start(party, fighters)
    raise Refused, I18n.t("combats.errors.no_participant") if fighters.empty?

    Combat.transaction do
      raise Refused, I18n.t("combats.errors.already_active") if Combat.active_for(party)

      combat = Combat.create!(party: party, round: 1)
      new(combat).send(:enroll, fighters)
      combat.update!(current_participant: combat.participants.reload.first)
      combat
    end
  rescue ActiveRecord::RecordNotUnique
    raise Refused, I18n.t("combats.errors.already_active")
  end

  def initialize(combat)
    @combat = combat
  end

  # Rolls the initiative of +fighter+ and inserts it after every participant
  # that acts before or with it; the current participant and the round stay.
  def add(fighter)
    locked do
      raise Refused, I18n.t("combats.errors.already_participant") if participant_of?(fighter)

      enroll([ fighter ])
      @combat.update!(current_participant: @combat.participants.reload.first) if @combat.current_participant_id.nil?
    end
  end

  # Removes +participant+; when it was the current one, the turn passes to the
  # following participant. Without any participant left the combat stays
  # open, without current participant, until the game master adds one or ends it.
  def remove(participant)
    locked do
      ordered = @combat.participants.to_a
      if @combat.current_participant_id == participant.id
        others = ordered.reject { |other| other.id == participant.id }
        others.empty? ? @combat.update!(current_participant: nil) : pass_turn(ordered)
      end
      participant.destroy!
      renumber(@combat.participants.reload)
    end
  end

  # The following participant becomes current and starts its turn; after the
  # last one, the first one and the round goes up.
  def next_turn
    locked { pass_turn(@combat.participants.to_a) }
  end

  # New order given as every participant id; only participants sharing the
  # same initiative total and Dexterity (a tie) may change places.
  def reorder(ids)
    locked do
      ordered = @combat.participants.to_a
      by_id = ordered.index_by(&:id)
      wanted = Array(ids).map { |id| by_id[Integer(id.to_s, 10)] }
      unless wanted.compact.size == ordered.size && wanted.uniq.size == ordered.size &&
             wanted.map(&:order_key) == ordered.map(&:order_key)
        raise Refused, I18n.t("combats.errors.invalid_order")
      end

      renumber(wanted)
    end
  rescue ArgumentError
    raise Refused, I18n.t("combats.errors.invalid_order")
  end

  def finish
    locked { @combat.update!(ended_at: Time.current, current_participant: nil) }
  end

  private

  def locked(&)
    Combat.transaction do
      @combat.lock!
      raise Refused, I18n.t("combats.errors.not_active") unless @combat.active?

      yield
    end
    @combat
  end

  def participant_of?(fighter)
    column = fighter.is_a?(Character) ? :character_id : :creature_token_id
    @combat.participants.exists?(column => fighter.id)
  end

  # Rolls one d20 per fighter, in the given order, then places each one after
  # the participants whose (initiative, Dexterity) is higher or equal.
  def enroll(fighters)
    entries = Rules::Initiative.roll(participants: fighters.each_with_index.map { |fighter, index| roll_input(fighter, index) },
                                     rng: SecureRandom)
    ordered = @combat.participants.to_a
    entries.each do |entry|
      fighter = fighters[entry.id]
      added = @combat.participants.create!(fighter_key(fighter) => fighter, initiative: entry.total,
                                           dexterity: dexterity_of(fighter)[:score], position: 0)
      index = ordered.index { |other| (other.order_key <=> added.order_key) == -1 } || ordered.size
      ordered.insert(index, added)
    end
    renumber(ordered)
  end

  def roll_input(fighter, index)
    dexterity = dexterity_of(fighter)
    { id: index, dexterity: dexterity[:score], dexterity_modifier: dexterity[:modifier] }
  end

  # Dexterity score and modifier: computed for a sheet, read on the bestiary
  # entry for a creature.
  def dexterity_of(fighter)
    if fighter.is_a?(Character)
      value = Rules::CharacterSheet.call(race: fighter.race, job: fighter.job, points: { dexterity: fighter.dexterity_points.to_i })
                                   .characteristics.fetch(:dexterity)
      { score: value[:total], modifier: value[:modifier] }
    else
      score = fighter.creature.dexterity
      { score: score, modifier: Rules::CharacterSheet.modifier(score) }
    end
  end

  def fighter_key(fighter) = fighter.is_a?(Character) ? :character : :creature_token

  def renumber(ordered)
    ordered.each_with_index { |participant, index| participant.update_columns(position: index) unless participant.position == index }
  end

  def pass_turn(ordered)
    return if ordered.empty?

    index = ordered.index { |participant| participant.id == @combat.current_participant_id }
    following = index.nil? ? 0 : index + 1
    @combat.round += 1 if index && following >= ordered.size
    successor = ordered[following % ordered.size]
    successor.start_turn!
    @combat.update!(current_participant: successor)
  end
end

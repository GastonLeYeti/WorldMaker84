# Records one roll of the dice history of a party, virtual (thrown by the dice
# engine, the client never provides a result) or physical (values read on real
# dice, validated against the range of each die). Every request is validated
# before any draw or write; a refusal raises Refused with French messages and
# saves nothing. The author and the party come from the caller, never from the
# request. Everything derived (total, composition of a physical entry) is
# computed here.
class DiceRollCreation
  # Technical bound of a modifier, so that it always fits the integer columns.
  MAX_MODIFIER = 1_000_000

  # Refused input, with the messages to show to the user.
  class Refused < StandardError
    attr_reader :messages

    def initialize(messages)
      @messages = messages
      super(messages.join(" "))
    end
  end

  def initialize(party:, user:, rng: SecureRandom)
    @party = party
    @user = user
    @rng = rng
  end

  # attributes: composition, modifier, advantage, advantage_sides (plain Hash,
  # string keys). Returns the saved DiceRoll.
  def virtual(attributes)
    modifier = attributes.fetch("modifier", 0)
    refuse!(:modifier) unless valid_modifier?(modifier)
    result = Rules::MixedRoll.roll(composition: attributes["composition"], modifier: modifier, rng: @rng,
                                   advantage: attributes.fetch("advantage", "none"),
                                   advantage_sides: attributes["advantage_sides"])
    save("virtual", attributes["composition"], result.dice, modifier, result.total, attributes)
  rescue Rules::MixedRoll::Invalid => e
    refuse!(e.code)
  end

  # attributes: dice [{ "sides", "value" }, ...], modifier.
  def physical(attributes)
    modifier = attributes.fetch("modifier", 0)
    refuse!(:modifier) unless valid_modifier?(modifier)
    dice = physical_dice(attributes["dice"])
    save("physical", composition_of(dice), dice, modifier, Rules::MixedRoll.total_of(dice, modifier), {})
  end

  private

  def valid_modifier?(modifier) = modifier.is_a?(Integer) && modifier.abs <= MAX_MODIFIER

  def physical_dice(entries)
    refuse!(:no_dice) unless entries.is_a?(Array) && entries.any?
    refuse!(:too_many_dice) if entries.size > Rules::Dice::MAX_DICE_PER_ROLL
    entries.map { |entry| physical_die(entry) }
  end

  def physical_die(entry)
    refuse!(:die) unless entry.is_a?(Hash) && Rules::Dice::SUPPORTED_SIDES.include?(entry["sides"])
    refuse!(:value) unless entry["value"].is_a?(Integer) && entry["value"].between?(1, entry["sides"])

    { "sides" => entry["sides"], "value" => entry["value"], "kept" => true }
  end

  # [{ "sides" => 6, "count" => 2 }, ...] in order of first appearance.
  def composition_of(dice)
    dice.group_by { |die| die["sides"] }.map { |sides, group| { "sides" => sides, "count" => group.size } }
  end

  def save(mode, composition, dice, modifier, total, attributes)
    advantage = attributes.fetch("advantage", "none")
    DiceRoll.create!(party: @party, user: @user, mode: mode, composition: composition, modifier: modifier,
                     advantage: advantage, advantage_sides: advantage == "none" ? nil : attributes["advantage_sides"],
                     dice: dice, total: total)
  rescue ActiveRecord::RecordInvalid => e
    raise Refused, e.record.errors.full_messages
  end

  def refuse!(code)
    raise Refused, [ I18n.t("dice_roll_creation.errors.#{code}", max: Rules::Dice::MAX_DICE_PER_ROLL) ]
  end
end

# One entry of the dice history of a party: a virtual roll or a physical entry,
# in the same table. A roll is append-only: once recorded it is read-only (no
# update, no destroy). Everything derived (dice against the composition,
# advantage, total) is validated here, never trusted from the client.
#
# - composition: [{ "sides" => 20, "count" => 1 }, ...], mixed rolls allowed;
# - advantage: ONE die of `advantage_sides` is thrown twice, the best (or
#   worst) of the pair is kept; the second throw counts in the cap of 10 dice;
# - dice: every die actually thrown, [{ "sides", "value", "kept" }];
# - total: sum of the kept dice plus the modifier.
class DiceRoll < ApplicationRecord
  SIDES = [ 4, 6, 8, 10, 12, 20 ].freeze
  MAX_DICE = 10

  belongs_to :party
  belongs_to :user

  enum :mode, { virtual: "virtual", physical: "physical" }, validate: true
  enum :advantage, { none: "none", advantage: "advantage", disadvantage: "disadvantage" }, prefix: true, validate: true

  validates :mode, :advantage, presence: true
  validates :modifier, :total, numericality: { only_integer: true }
  validate :composition_well_formed
  validate :dice_well_formed
  validate :dice_match_composition
  validate :advantage_consistent
  validate :total_matches_kept_dice

  scope :chronological, -> { order(:created_at, :id) }

  # Append-only: a persisted roll can neither be updated nor destroyed.
  def readonly? = persisted? || super

  private

  def groups = composition.is_a?(Array) ? composition : []

  def thrown = dice.is_a?(Array) ? dice : []

  def composition_well_formed
    valid = composition.is_a?(Array) && composition.any? && composition.all? { |g| valid_group?(g) }
    errors.add(:composition, :invalid) unless valid
  end

  def valid_group?(group)
    group.is_a?(Hash) && SIDES.include?(group["sides"]) && group["count"].is_a?(Integer) && group["count"] >= 1
  end

  def dice_well_formed
    valid = dice.is_a?(Array) && dice.any? && dice.all? { |d| valid_die?(d) }
    errors.add(:dice, :invalid) unless valid
    errors.add(:dice, :too_many, count: MAX_DICE) if thrown.size > MAX_DICE
  end

  def valid_die?(die)
    die.is_a?(Hash) && SIDES.include?(die["sides"]) && die["value"].is_a?(Integer) &&
      die["value"].between?(1, die["sides"]) && [ true, false ].include?(die["kept"])
  end

  # Dice thrown per type = dice asked per type, plus the second throw of the
  # advantage type.
  def dice_match_composition
    return if errors.any? || !advantage_well_typed?

    errors.add(:dice, :mismatch) unless thrown.group_by { |d| d["sides"] }.transform_values(&:size) == expected_counts
  end

  def expected_counts
    counts = groups.group_by { |g| g["sides"] }.transform_values { |gs| gs.sum { |g| g["count"] } }
    counts[advantage_sides] += 1 if !advantage_none? && counts.key?(advantage_sides)
    counts
  end

  def advantage_well_typed? = advantage_none? || groups.any? { |g| g["sides"] == advantage_sides }

  def advantage_consistent
    return if errors.any?

    if advantage_none?
      errors.add(:advantage, :invalid) if advantage_sides.present? || thrown.any? { |d| !d["kept"] }
    elsif !advantage_well_typed? || !discard_matches_advantage?
      errors.add(:advantage, :invalid)
    end
  end

  # Exactly one die is discarded, of the advantage type; it loses against a
  # kept die of that type (advantage) or wins against it (disadvantage).
  def discard_matches_advantage?
    discarded = thrown.reject { |d| d["kept"] }
    return false unless discarded.one? && discarded.first["sides"] == advantage_sides

    kept_values = thrown.select { |d| d["kept"] && d["sides"] == advantage_sides }.pluck("value")
    lost = discarded.first["value"]
    advantage_advantage? ? kept_values.any? { |v| v >= lost } : kept_values.any? { |v| v <= lost }
  end

  def total_matches_kept_dice
    return if errors.any?

    errors.add(:total, :invalid) unless total == thrown.select { |d| d["kept"] }.sum { |d| d["value"] } + modifier
  end
end

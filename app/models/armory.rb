# Item of the arsenal of a universe: a weapon or an armor (category), with an
# armor value that is always 0 for a weapon. Carries optional weapon attributes (kind,
# damage, range in cells, rarity), a range type (targeted or area, tied to the
# kind) and two independent restrictions, races and jobs, each either "all" or a
# list of the same universe. An area weapon also carries its shape and its size
# (Rules::AreaShapes); any other item has neither. The server decides who may equip it.
class Armory < ApplicationRecord
  belongs_to :universe
  belongs_to :source_universe, class_name: "Universe", optional: true
  has_many :armory_races, dependent: :destroy
  has_many :armory_jobs, dependent: :destroy
  has_many :allowed_races, through: :armory_races, source: :race
  has_many :allowed_jobs, through: :armory_jobs, source: :job

  DAMAGE_FORMAT = /\A[1-9]\d*d[1-9]\d*(\+\d+)?\z/

  enum :range_type, { targeted: "targeted", area: "area" }, validate: { allow_nil: true }
  enum :kind, { melee: "melee", ranged: "ranged", thrown: "thrown", explosive: "explosive", power: "power" },
       prefix: true, validate: { allow_nil: true }
  enum :rarity, Rarity::ENUM_VALUES, prefix: true, validate: { allow_nil: true }
  enum :category, { weapon: "weapon", armor: "armor" }, prefix: true, validate: true

  validates :name, presence: true
  validates :damage, format: { with: DAMAGE_FORMAT }, allow_nil: true
  validates :range, numericality: { only_integer: true, greater_than_or_equal_to: 1 }, allow_nil: true
  # Armor value summed into the defense of the wearer; a weapon never carries one.
  validates :armor_value, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :armor_value, numericality: { equal_to: 0 }, if: :category_weapon?
  validate :range_type_matches_kind
  validate :area_matches_range_type
  validate :restrictions_stay_in_universe
  validate :restriction_lists_match_flags

  # Converts a draft rarity label ("peu commun") into its key, for the seed loader.
  def self.rarity_from_label(label) = Rarity.from_label(label)

  # Range used in combat, in cells: an item without range reaches one cell, a
  # line or a cone goes as far as its own size.
  def combat_range = Rules::AreaShapes.directional?(area_shape) ? area_size : (range || 1)

  # Rule OR of docs/armes-et-inventaire.md. "All races" / "all jobs" means no
  # constraint on that axis and never opens the item on its own when the other
  # axis is a list.
  def equippable_by?(race:, job:)
    return true if all_races? && all_jobs?
    return job_allowed?(job) if all_races?
    return race_allowed?(race) if all_jobs?

    race_allowed?(race) || job_allowed?(job)
  end

  private

  # Melee has no range type, explosive is always area, ranged and thrown are
  # targeted or area, power is free. Without kind (items created before the
  # weapon attributes) a range type is required, as it always was.
  def range_type_matches_kind
    return if range_type_invalid?

    errors.add(:range_type, :inclusion) unless range_type_allowed_for_kind?
  end

  def range_type_allowed_for_kind?
    case kind
    when "melee" then range_type.nil?
    when "explosive" then range_type == "area"
    when "power" then true
    else !range_type.nil?
    end
  end

  # Shape and size known and consistent for an area weapon, both empty otherwise.
  def area_matches_range_type
    return check_no_area unless range_type == "area"

    sizes = Rules::AreaShapes::SIZES[area_shape]
    if sizes.nil?
      errors.add(:area_shape, area_shape.nil? ? :blank : :inclusion)
    elsif sizes.exclude?(area_size)
      errors.add(:area_size, area_size.nil? ? :blank : :inclusion)
    end
  end

  def check_no_area
    errors.add(:area_shape, :present) unless area_shape.nil?
    errors.add(:area_size, :present) unless area_size.nil?
  end

  def range_type_invalid? = errors.key?(:range_type)

  def race_allowed?(race) = allowed_races.any? { |allowed| allowed.id == race&.id }

  def job_allowed?(job) = allowed_jobs.any? { |allowed| allowed.id == job&.id }

  # Listed races and jobs must belong to the universe of the item.
  def restrictions_stay_in_universe
    errors.add(:allowed_races, :other_universe) if allowed_races.any? { |race| race.universe_id != universe_id }
    errors.add(:allowed_jobs, :other_universe) if allowed_jobs.any? { |job| job.universe_id != universe_id }
  end

  # A list restriction needs a non-empty list; "all" carries no list.
  def restriction_lists_match_flags
    check_list(:allowed_races, all_races?, allowed_races)
    check_list(:allowed_jobs, all_jobs?, allowed_jobs)
  end

  def check_list(attribute, all, list)
    errors.add(attribute, :present) if all && list.any?
    errors.add(attribute, :blank) if !all && list.empty?
  end
end

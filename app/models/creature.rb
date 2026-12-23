# Bestiary entry of a universe (never of a party): six fixed characteristics,
# hit points, a short behavior and a rarity of the shared scale. Characteristics
# are integers 1..30, hit points 1..999, behavior at most 280 characters.
class Creature < ApplicationRecord
  ABILITIES = %i[strength dexterity constitution intelligence wisdom charisma].freeze
  BEHAVIOR_MAX_LENGTH = 280

  belongs_to :universe
  belongs_to :source_universe, class_name: "Universe", optional: true
  has_many :creature_tokens, dependent: :restrict_with_error

  enum :rarity, Rarity::ENUM_VALUES, prefix: true, validate: true

  validates :name, presence: true, uniqueness: { scope: :universe_id }
  validates(*ABILITIES, numericality: { only_integer: true, in: 1..30 })
  validates :hit_points, numericality: { only_integer: true, in: 1..999 }
  validates :behavior, length: { maximum: BEHAVIOR_MAX_LENGTH }
end

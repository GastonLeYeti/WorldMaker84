# Job (métier) of a universe: characteristic modifiers and an own skill,
# chosen by a player independently of the race.
class Job < ApplicationRecord
  include CharacteristicTemplate

  # Allowed hit dice, chosen by the GM like the modifiers.
  HIT_DICE = %w[d6 d8 d10 d12].freeze

  validates :hit_die, inclusion: { in: HIT_DICE }

  has_many :armory_jobs, dependent: :restrict_with_error
  has_many :characters, dependent: :restrict_with_error
end

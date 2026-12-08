# Race of a universe: characteristic modifiers and an own skill, chosen by a
# player independently of the job.
class Race < ApplicationRecord
  include CharacteristicTemplate

  has_many :armory_races, dependent: :restrict_with_error
  has_many :characters, dependent: :restrict_with_error
end

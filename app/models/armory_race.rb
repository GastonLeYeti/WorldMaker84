# Race listed in the race restriction of an armory.
class ArmoryRace < ApplicationRecord
  belongs_to :armory
  belongs_to :race
end

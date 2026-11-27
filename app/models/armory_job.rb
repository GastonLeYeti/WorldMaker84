# Job listed in the job restriction of an armory.
class ArmoryJob < ApplicationRecord
  belongs_to :armory
  belongs_to :job
end

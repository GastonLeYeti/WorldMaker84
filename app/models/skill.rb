# Skill of the single global pool (20 at launch), shared by every universe and
# frozen in V1: seeded by the platform, edited by nobody through the
# application. It deliberately holds no reference to a universe.
class Skill < ApplicationRecord
  validates :name, presence: true, uniqueness: { case_sensitive: false }
end

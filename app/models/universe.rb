# Narrative frame holding the referential content (races, jobs, armory,
# creatures). Either official (platform seed, no owner, read only once saved)
# or owned by one game master. A blank universe is an owned universe that has no
# content yet; the six characteristics belong to the engine, not to a universe.
class Universe < ApplicationRecord
  belongs_to :owner, class_name: "User", optional: true
  has_many :races, dependent: :restrict_with_error
  has_many :jobs, dependent: :restrict_with_error
  has_many :armories, dependent: :restrict_with_error
  has_many :parties, dependent: :restrict_with_error

  validates :name, presence: true
  validate :owner_matches_official_flag

  # Official universes are read only: updates and destroy raise ReadOnlyRecord.
  # Based on the stored value, so flipping the flag in memory does not unlock it.
  def readonly?
    super || (persisted? && official_in_database == true)
  end

  private

  def owner_matches_official_flag
    errors.add(:owner, :forbidden) if official? && owner_id.present?
    errors.add(:owner, :required) if !official? && owner_id.blank?
  end
end

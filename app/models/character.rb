# Character sheet of a player in a party. The 6 points are spread over the
# characteristics from the start. Derived values (characteristics, own skills
# of the race and of the job) are read on the race and the job or computed by
# Rules::CharacterSheet, never stored here.
class Character < ApplicationRecord
  POINT_COLUMNS = %i[strength_points dexterity_points constitution_points
                     intelligence_points wisdom_points charisma_points].freeze
  TOTAL_POINTS = 6
  NAME_MAX_LENGTH = 30

  belongs_to :party
  belongs_to :user
  belongs_to :race
  belongs_to :job
  belongs_to :bonus_skill, class_name: "Skill"

  normalizes :name, with: ->(name) { name.strip }
  validates :name, presence: true, length: { maximum: NAME_MAX_LENGTH }
  validates :vision_adjustment, numericality: { only_integer: true, in: -10..10 }
  validates :user_id, uniqueness: { scope: :party_id }
  validates(*POINT_COLUMNS, numericality: { only_integer: true, greater_than_or_equal_to: 0 })
  validate :points_total_is_six
  validate :race_in_party_universe
  validate :job_in_party_universe
  validate :bonus_skill_not_already_acquired

  has_one :token_position, dependent: :restrict_with_error
  has_many :combat_participants, dependent: :restrict_with_error
  after_create { TokenPosition.place_initial!(self) }

  # Sum of the spread points (nil values count for 0).
  def points_total = POINT_COLUMNS.sum { |column| self[column].to_i }

  # Max hit points (option B), computed on read from the race, the job and the
  # spread points; nothing is stored, a forged value is never read.
  def max_hit_points
    constitution = Rules::CharacterSheet.call(race: race, job: job, points: { constitution: constitution_points.to_i })
                                        .characteristics.fetch(:constitution)
    Rules::CharacterSheet.max_hit_points(hit_die: job.hit_die, constitution_modifier: constitution[:modifier])
  end

  # Current hit points: the stored value once the game master changed them
  # (NULL before), never above the maximum computed on read.
  def current_hit_points
    stored = self[:current_hit_points]
    max = max_hit_points
    stored.nil? ? max : [ stored, max ].min
  end

  private

  def points_total_is_six
    errors.add(:base, :points_total, count: TOTAL_POINTS) unless points_total == TOTAL_POINTS
  end

  def race_in_party_universe
    errors.add(:race, :invalid) unless same_universe?(race)
  end

  def job_in_party_universe
    errors.add(:job, :invalid) unless same_universe?(job)
  end

  # A pool skill named like the racial or the job skill is already acquired.
  def bonus_skill_not_already_acquired
    return if bonus_skill.nil? || race.nil? || job.nil?

    errors.add(:bonus_skill, :already_acquired) if Rules::CharacterSheet.already_acquired?(bonus_skill.name, race: race, job: job)
  end

  def same_universe?(template)
    template.nil? || party.nil? || template.universe_id == party.universe_id
  end
end

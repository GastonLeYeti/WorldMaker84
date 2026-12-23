# Instance of a creature of the bestiary standing on a cell of the principal
# map of a party. Several instances of a creature are told apart by a number
# (« Loup des brumes 2 »); each has its own current hit points, initialised to
# the hit points of the creature. The creature belongs to the universe of the
# party; the cell is inside the grid, not a wall, and holds no pawn and no
# other instance. A player's view goes through a projection, never this model.
class CreatureToken < ApplicationRecord
  belongs_to :map_state
  belongs_to :creature
  has_many :combat_participants, dependent: :restrict_with_error

  validates :x, :y, numericality: { only_integer: true }
  validates :current_hit_points, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validate :creature_in_party_universe
  validate :cell_free

  before_validation :set_number_and_hit_points, on: :create

  # Display name: the creature name followed by the instance number.
  def name = "#{creature.name} #{number}"

  def max_hit_points = creature.hit_points

  # Bounded to the maximum in case the bestiary entry was lowered since.
  def current_hit_points_bounded = [ current_hit_points.to_i, max_hit_points ].min

  private

  # The first instance of a creature on the map is 1, then the next free number.
  def set_number_and_hit_points
    return if map_state.nil? || creature.nil?

    self.number ||= (self.class.where(map_state_id: map_state_id, creature_id: creature_id).maximum(:number) || 0) + 1
    self.current_hit_points ||= creature.hit_points
  end

  def creature_in_party_universe
    return if map_state.nil? || creature.nil?

    errors.add(:creature, :invalid) unless creature.universe_id == map_state.party.universe_id
  end

  def cell_free
    return if map_state.nil?

    error = MapCell.placement_error(map_state, x, y, ignore: self)
    errors.add(:base, error) if error
  end
end

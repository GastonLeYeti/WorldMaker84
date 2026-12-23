# Pawn of a character on the principal map of its party. The cell [x, y]
# (x = column, y = row) lies inside the grid, is not a wall, and the character
# has a single pawn (also enforced by a unique index). A player's view of the
# pawns goes through a projection, never this model.
class TokenPosition < ApplicationRecord
  belongs_to :map_state
  belongs_to :character

  validates :x, :y, numericality: { only_integer: true }
  validates :character_id, uniqueness: true
  validate :cell_inside_grid
  validate :cell_not_a_wall
  validate :cell_not_occupied
  validate :character_in_map_party

  # Puts the pawn of a freshly created sheet on the start point of the map of
  # its party, or on the nearest free cell. Nothing without map or start point.
  def self.place_initial!(character)
    map = character.party.map_state
    start = map&.start_points&.first
    return if start.nil?

    x, y = Pawns::NearestFreeCell.call(cells: map.cells, start: start, taken: taken_cells(map))
    create_pawn!(map_state: map, character: character, x: x, y: y) if x
  end

  # Raised by place_missing! when a sheet cannot get a pawn (no free cell).
  class NoFreeCell < StandardError; end

  # Gives a pawn to every sheet of the map's party that has none, on the start
  # point or the nearest free cell. Sheets that already have a pawn are left
  # alone. Does nothing without start point. Raises NoFreeCell when a sheet
  # cannot be placed: call it inside a transaction so nothing is kept.
  def self.place_missing!(map)
    start = map.start_points.first
    return if start.nil?

    taken = taken_cells(map)
    map.party.characters.where.not(id: where(map_state: map).select(:character_id)).order(:id).each do |character|
      x, y = Pawns::NearestFreeCell.call(cells: map.cells, start: start, taken: taken)
      raise NoFreeCell if x.nil?

      create_pawn!(map_state: map, character: character, x: x, y: y)
      taken << [ x, y ]
    end
  end

  # Cells holding a pawn or a creature instance.
  def self.taken_cells(map) = where(map_state: map).pluck(:x, :y) + CreatureToken.where(map_state: map).pluck(:x, :y)
  private_class_method :taken_cells

  # create! where losing the cell to a concurrent writer (unique index) is a
  # validation error, not a database exception. The savepoint keeps the caller's
  # transaction usable until it is rolled back.
  def self.create_pawn!(**attributes)
    transaction(requires_new: true) { create!(**attributes) }
  rescue ActiveRecord::RecordNotUnique
    pawn = new(**attributes)
    pawn.errors.add(:base, :occupied)
    raise ActiveRecord::RecordInvalid, pawn
  end
  private_class_method :create_pawn!

  private

  def cell_inside_grid
    return if map_state.nil? || !x.is_a?(Integer) || !y.is_a?(Integer)

    errors.add(:base, :outside_grid) unless inside_grid?
  end

  def cell_not_a_wall
    return unless inside_grid?

    errors.add(:base, :on_wall) if map_state.cells[y][x] == "wall"
  end

  def cell_not_occupied
    return unless inside_grid?

    errors.add(:base, :occupied) if self.class.where(map_state_id: map_state_id, x: x, y: y).where.not(id: id).exists?
    errors.add(:base, :occupied_by_creature) if CreatureToken.where(map_state_id: map_state_id, x: x, y: y).exists?
  end

  def character_in_map_party
    return if map_state.nil? || character.nil?

    errors.add(:character, :invalid) unless character.party_id == map_state.party_id
  end

  def inside_grid?
    map_state && x.is_a?(Integer) && y.is_a?(Integer) &&
      x.between?(0, map_state.width - 1) && y.between?(0, map_state.height - 1)
  end
end

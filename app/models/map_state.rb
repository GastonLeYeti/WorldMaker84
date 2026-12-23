# Principal map of a party: a width x height square grid. Each cell carries a
# kind; cells[y][x] (x = column, row 0 on top). The start point of the pawns is
# an [x, y] pair (none yet is accepted, never more than one) and cannot lie on
# a wall. A map is created unpublished (published_at empty): players see nothing
# of it until the game master publishes it. A player's view of the map goes through a projection, never this model.
class MapState < ApplicationRecord
  CELL_KINDS = %w[empty terrain wall city building].freeze
  MAX_CITIES = 2
  MAX_START_POINTS = 1
  MAX_SIZE = 100

  belongs_to :party
  has_many :token_positions, dependent: :restrict_with_error
  has_many :creature_tokens, dependent: :restrict_with_error

  validates :width, :height, numericality: { only_integer: true, greater_than_or_equal_to: 1,
                                                   less_than_or_equal_to: MAX_SIZE }
  validates :party_id, uniqueness: true
  validate :cells_fit_the_grid
  validate :cities_within_limit
  validate :start_points_valid

  # The history of the seen cells is indexed by the grid size: a new size starts it over.
  before_save :reset_seen_cells, if: -> { persisted? && (will_save_change_to_width? || will_save_change_to_height?) }

  def published? = published_at.present?

  # Atomically sets the publication date (UTC) when none is set yet. Returns
  # true for the call that published the map, false when it already was.
  def publish!(at = Time.current)
    changed = self.class.where(id: id, published_at: nil).update_all(published_at: at, updated_at: at)
    reload
    changed == 1
  end

  private

  def reset_seen_cells = self.seen_cells = ""

  # Every row has `width` cells, there are `height` rows, all of a known kind.
  def cells_fit_the_grid
    return unless dimensions_valid?

    rows = cells
    shaped = rows.is_a?(Array) && rows.size == height &&
             rows.all? { |row| row.is_a?(Array) && row.size == width }
    return errors.add(:cells, :outside_grid) unless shaped

    errors.add(:cells, :unknown_kind) unless rows.flatten.all? { |kind| CELL_KINDS.include?(kind) }
  end

  def cities_within_limit
    return unless grid_shaped?

    errors.add(:cells, :too_many_cities, count: MAX_CITIES) if cells.flatten.count("city") > MAX_CITIES
  end

  def start_points_valid
    points = start_points
    return errors.add(:start_points, :invalid) unless points.is_a?(Array)

    errors.add(:start_points, :too_many, count: MAX_START_POINTS) if points.size > MAX_START_POINTS
    points.each { |point| validate_start_point(point) }
  end

  def validate_start_point(point)
    unless point.is_a?(Array) && point.size == 2 && point.all?(Integer) && inside_grid?(*point)
      return errors.add(:start_points, :outside_grid)
    end

    errors.add(:start_points, :on_wall) if grid_shaped? && cells[point[1]][point[0]] == "wall"
  end

  def inside_grid?(x, y)
    dimensions_valid? && x.between?(0, width - 1) && y.between?(0, height - 1)
  end

  def dimensions_valid? = width.is_a?(Integer) && height.is_a?(Integer) &&
    width.between?(1, MAX_SIZE) && height.between?(1, MAX_SIZE)

  def grid_shaped?
    dimensions_valid? && cells.is_a?(Array) && cells.size == height &&
      cells.all? { |row| row.is_a?(Array) && row.size == width }
  end
end

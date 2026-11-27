# Edit batch of the principal map of a party by its game master: cell changes
# ({x, y, kind}, "empty" being the eraser) and / or a new start point. The batch
# is all or nothing: it is applied to a copy of the grid, checked with the
# invariants of MapState, and nothing is written unless everything is valid.
# Placing the start point gives a pawn to the sheets that have none, in the
# same transaction. Error messages are French (fr.yml).
class MapEdit
  # A batch never needs more changes than the largest grid has cells.
  MAX_CHANGES = MapState::MAX_SIZE**2

  attr_reader :errors

  # +params+ is the permitted hash: changes (array of x / y / kind) and
  # start_point ([x, y]); width and height are only checked, never applied.
  def initialize(map, params)
    @map = map
    @params = params
    @errors = []
  end

  # Applies the batch. Returns true when saved; otherwise +errors+ is filled
  # and nothing is written.
  def call
    check_dimensions
    check_shapes
    return false unless errors.empty?

    apply_changes
    apply_start_point
    return fail_with(map.errors.full_messages) unless errors.empty? && map.valid?

    save_with_pawns
  rescue TokenPosition::NoFreeCell
    fail_with([ I18n.t("parties.map.errors.no_free_cell") ])
  rescue ActiveRecord::RecordInvalid => e
    fail_with(e.record.errors.full_messages)
  end

  private

  attr_reader :map, :params

  def changes = params[:changes]
  def start_point = params[:start_point]

  def check_dimensions
    %i[width height].each do |key|
      next unless params.key?(key)

      raw = params[key]
      value = Integer(raw, 10, exception: false) if raw.is_a?(Integer) || raw.to_s.match?(/\A-?\d+\z/)
      errors << I18n.t("parties.map.errors.#{key}", max: MapState::MAX_SIZE) unless value&.between?(1, MapState::MAX_SIZE)
    end
  end

  def check_shapes
    errors << I18n.t("parties.map.errors.edit_changes") if params.key?(:changes) && !changes.is_a?(Array)
    errors << I18n.t("parties.map.errors.edit_too_many_changes", max: MAX_CHANGES) if changes.is_a?(Array) && changes.size > MAX_CHANGES
    errors << I18n.t("parties.map.errors.edit_start_point") if params.key?(:start_point) && !integer_pair?(start_point)
  end

  def integer_pair?(value) = value.is_a?(Array) && value.size == 2 && value.all?(Integer)

  def apply_changes
    return unless changes.is_a?(Array)

    cells = map.cells.map(&:dup)
    changes.each { |change| apply_change(cells, change) }
    map.cells = cells if errors.empty?
  end

  def apply_change(cells, change)
    x = change[:x]
    y = change[:y]
    kind = change[:kind].to_s
    return errors << I18n.t("parties.map.errors.edit_cell_outside_grid") unless inside_grid?(x, y)
    return errors << I18n.t("parties.map.errors.edit_unknown_kind", kind: kind) unless MapState::CELL_KINDS.include?(kind)

    cells[y][x] = kind
  end

  def inside_grid?(x, y)
    x.is_a?(Integer) && y.is_a?(Integer) && x.between?(0, map.width - 1) && y.between?(0, map.height - 1)
  end

  def apply_start_point
    map.start_points = [ start_point ] if integer_pair?(start_point)
  end

  def fail_with(messages)
    errors.concat(messages)
    false
  end

  # The map and the missing pawns are saved together, or not at all.
  def save_with_pawns
    ActiveRecord::Base.transaction do
      map.save!
      TokenPosition.place_missing!(map) if integer_pair?(start_point)
    end
    true
  end
end

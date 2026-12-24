# Options of a participant of the active combat: cells it reaches, cells and
# targets within the range of a weapon, cells and participants touched by an
# area. Everything is computed on the CombatViewpoint of the member who asks,
# and nothing is stored nor broadcast (docs/combat.md).
class CombatTactics
  # Refusal of an aim, with a French message.
  class InvalidAim < StandardError; end

  def initialize(participant, viewpoint)
    @participant = participant
    @viewpoint = viewpoint
    @cell = participant.cell || raise(ActiveRecord::RecordNotFound)
  end

  # { [x, y] => cost } of the cells the participant may move to: with the cells
  # left during its turn, around its start cell during the placement phase.
  def moves
    @participant.combat.placement? ? placement_moves : moves_from(@cell, @participant.movement_left)
  end

  # Cells within the range of +weapon+ (a diagonal counts for one), the cell of
  # the attacker included, the known walls excluded.
  def cells_in_range(weapon)
    grid = @viewpoint.effect_grid
    columns, rows = [ grid.width, grid.height ].zip(@cell).map { |size, at| span(at, weapon.combat_range, size) }
    columns.to_a.product(rows.to_a).reject { |cell| grid.opaque?(*cell) }
  end

  # Participants the weapon may aim at. A targeted weapon also needs the
  # attacker to see them; an area weapon only needs the range.
  def targets(weapon)
    in_range = shown_participants.select do |other|
      other.id != @participant.id && Rules::Movement.distance(@cell, other.cell) <= weapon.combat_range
    end
    weapon.area? || in_range.empty? ? in_range : in_range.select { |other| sight(weapon).include?(other.cell) }
  end

  # Raises InvalidAim unless +weapon+ may be aimed at +aim+ (thrown towards
  # +direction+ for a line or a cone) from the cell of the attacker.
  def check_aim!(weapon, aim:, direction:)
    raise InvalidAim, I18n.t("combats.errors.invalid_aim") unless valid_aim?(weapon, aim, direction)
  end

  # Cells touched by +weapon+: its shape for an area weapon, the aimed cell alone
  # for any other. An aim laid on a wall touches nothing.
  def touched_cells(weapon, aim:, direction:)
    grid = @viewpoint.effect_grid
    return [ aim ].reject { |cell| grid.opaque?(*cell) } unless weapon.area?

    Rules::AreaShapes.cells(shape: weapon.area_shape, size: weapon.area_size, grid: grid, origin: @cell, aim: aim, direction: direction)
  end

  # Participants standing on +cells+, the attacker and its allies included.
  def standing_on(cells) = shown_participants.select { |other| cells.include?(other.cell) }

  private

  def placement_moves
    start = @participant.start_cell || @cell
    moves = moves_from(start, Rules::Movement::PLACEMENT_CELLS)
    moves[start] = 0 if start != @cell && @viewpoint.destination?(start) && obstacles.values.flatten(1).exclude?(start)
    moves.except(@cell)
  end

  def moves_from(origin, steps)
    Rules::Movement.reachable(grid: @viewpoint.path_grid, from: origin, steps: steps, **obstacles)
                   .select { |cell, _| @viewpoint.destination?(cell) }
  end

  # The other camp blocks the way, one's own camp is crossed.
  def obstacles
    @obstacles ||= begin
      camps = { "player" => shown_cells(@viewpoint.map.token_positions), "hostile" => shown_cells(@viewpoint.map.creature_tokens) }
      { occupied: camps.delete(@participant.kind), blocked: camps.values.first }
    end
  end

  def shown_cells(tokens) = tokens.pluck(:x, :y).select { |cell| cell != @cell && @viewpoint.shows?(cell) }

  # The attacker always knows about itself.
  def shown_participants
    @shown_participants ||= @participant.combat.participants.includes({ character: :token_position }, { creature_token: :creature })
                                        .select { |other| other.cell && (other.id == @participant.id || @viewpoint.shows?(other.cell)) }
  end

  # Cells the attacker sees: the field of view of a character; a creature has
  # no vision radius, only the walls stop it.
  def sight(weapon)
    @sight ||= if @participant.character
      @viewpoint.view_of(@participant.character.token_position)
    else
      grid = @viewpoint.effect_grid
      # The reach is Euclidean: twice the range covers its corners.
      radius = [ weapon.combat_range * 2, grid.width + grid.height ].min
      Fog::SymmetricShadowcasting.visible_cells(grid: grid, origin: @cell, radius: radius)
    end
  end

  def valid_aim?(weapon, aim, direction)
    return Rules::AreaShapes::DIRECTIONS.key?(direction) if Rules::AreaShapes.directional?(weapon.area_shape)
    return false if aim.nil? || @viewpoint.effect_grid.opaque?(*aim)
    return false if Rules::Movement.distance(@cell, aim) > weapon.combat_range

    weapon.area? || sight(weapon).include?(aim)
  end

  # Coordinates within +reach+ of +at+ on an axis of +size+ cells.
  def span(at, reach, size) = ([ at - reach, 0 ].max..[ at + reach, size - 1 ].min)
end

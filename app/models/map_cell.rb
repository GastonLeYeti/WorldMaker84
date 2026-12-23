# Placement rule shared by the pawns and the creature instances of a map: the
# cell lies inside the grid, is not a wall, and holds neither a pawn nor a
# creature instance (other than +ignore+, the record being placed).
module MapCell
  module_function

  # Error key (:outside_grid, :on_wall, :occupied), nil when the cell is free.
  def placement_error(map, x, y, ignore: nil)
    return :outside_grid unless inside?(map, x, y)
    return :on_wall if map.cells[y][x] == "wall"

    :occupied if occupied?(map, x, y, ignore)
  end

  def inside?(map, x, y)
    x.is_a?(Integer) && y.is_a?(Integer) && x.between?(0, map.width - 1) && y.between?(0, map.height - 1)
  end

  def occupied?(map, x, y, ignore)
    [ TokenPosition, CreatureToken ].any? do |model|
      scope = model.where(map_state_id: map.id, x: x, y: y)
      scope = scope.where.not(id: ignore.id) if ignore.is_a?(model) && ignore.persisted?
      scope.exists?
    end
  end
end

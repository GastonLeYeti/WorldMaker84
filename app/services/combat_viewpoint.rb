# What a member knows of the map when the server works out his options in a
# combat (reachable cells, range, targets, area). The game master works on the
# real map. A player works on what he knows only, so that no answer depends on
# what he cannot see (docs/combat.md, « Ce que sait le joueur »):
#
# - his known cells are those the table sees, those of the field of view of his
#   own pawn and, while the fog memory is on, those already seen;
# - an unknown cell is never crossed, and counts as empty for a range or an area;
# - a pawn or a creature exists for him only on a cell the table sees.
#
# Whether a cell is known is always asked before what it holds: the work done,
# hence the time of an answer, never depends on an unknown cell.
class CombatViewpoint
  # Grid port of Fog::SymmetricShadowcasting answering with a block.
  Grid = Struct.new(:width, :height, :blocker) do
    def opaque?(x, y)
      return true unless x.between?(0, width - 1) && y.between?(0, height - 1)

      blocker.call(x, y)
    end
  end

  attr_reader :map

  # +pawn+: the pawn of the player, nil for the game master.
  def initialize(map, pawn: nil)
    @map = map
    @pawn = pawn
  end

  # Grid for walking: walls and, for a player, unknown cells are closed.
  def path_grid = Grid.new(map.width, map.height, ->(x, y) { !known?(x, y) || wall?(x, y) })

  # Grid for a range or an area: only the walls he knows stop anything.
  def effect_grid = Grid.new(map.width, map.height, ->(x, y) { known?(x, y) && wall?(x, y) })

  # True when a fighter standing on +cell+ may be told to the viewer.
  def shows?(cell) = game_master? || table_view.include?(cell)

  # True when the viewer may choose +cell+ as the end of a move.
  def destination?(cell) = game_master? || in_sight?(cell)

  # Field of view of the character of +pawn+, computed once for the player's own.
  def view_of(pawn) = pawn == @pawn ? own_view : PartyVision.pawn_view(map, pawn)

  private

  def game_master? = @pawn.nil?

  def wall?(x, y) = map.cells[y][x] == Fog::CellsGrid::OPAQUE_KIND

  def known?(x, y) = game_master? || in_sight?([ x, y ]) || remembered?(x, y)

  def in_sight?(cell) = table_view.include?(cell) || own_view.include?(cell)

  def remembered?(x, y) = map.fog_memory? && Fog::SeenBitmap.seen?(map.seen_cells, width: map.width, x: x, y: y)

  def table_view = @table_view ||= PartyVision.visible_cells(map)

  def own_view = @own_view ||= PartyVision.pawn_view(map, @pawn)
end

# Helpers for the map model specs ("Modèle de carte" ticket).
#
# Contract asked of the developer (stated in the ticket comment). The ticket
# leaves the names free; the specs follow docs/architecture.md (`MapState`):
# - `MapState`: table map_states, `belongs_to :party`; integer attributes
#   `width` and `height` (cells, both >= 1);
# - `cells`: array of `height` rows, each an array of `width` strings, each one
#   a key of `MapState::CELL_KINDS` (exactly five kinds: empty, terrain, wall,
#   city, building; looked up by pattern so that "vide", "mur", "ville" are
#   tolerated). One city = one cell of kind city. Cells are addressed [x, y]
#   as cells[y][x] (x = column, row 0 on top);
# - `start_points`: array of [x, y] pairs, at most one (none is accepted: an
#   empty grid has no start yet); the start point cannot lie on a wall;
# - one principal map per party, refused by the model AND by the database
#   (unique index); at most 2 city cells; no cell outside width x height;
# - `MapStatePolicy` (Pundit) with `show?`, `create?`, `update?`, `destroy?`
#   granted to the game master of the map's party only, and a `Scope` that
#   lists only the maps of the parties the user leads;
# - factory `:map_state` in spec/factories/map_states.rb.
module MapStateHelpers
  KIND_PATTERNS = {
    empty: /empty|vide/, terrain: /terrain/, wall: /wall|mur/, city: /city|ville/, building: /building|batiment|bâtiment/
  }.freeze

  def kind(name)
    MapState::CELL_KINDS.map(&:to_s).find { |key| key.match?(KIND_PATTERNS.fetch(name)) }
  end

  def kinds = MapState::CELL_KINDS.map(&:to_s)

  # A width x height grid of one kind.
  def grid(width, height, fill = :empty)
    Array.new(height) { Array.new(width) { kind(fill) } }
  end

  # A grid where the listed [x, y] cells carry the given kind.
  def grid_with(width, height, marks)
    grid(width, height).tap do |rows|
      marks.each { |(x, y), name| rows[y][x] = kind(name) }
    end
  end

  def build_map(party, width: 6, height: 4, cells: nil, start_points: [], **attributes)
    MapState.new({ party: party, width: width, height: height, cells: cells || grid(width, height),
                   start_points: start_points }.merge(attributes))
  end

  def normalized_cells(map) = map.cells.map { |row| row.map(&:to_s) }
  def normalized_starts(map) = map.start_points.map { |point| point.map(&:to_i) }

  # True when saving the map is refused by validation and writes nothing.
  def refused_without_writing?(map)
    before = MapState.count
    saved = begin
      map.save
    rescue ActiveRecord::RecordInvalid, ActiveRecord::RecordNotSaved
      false
    end
    !saved && MapState.count == before
  end

  # Persists the record skipping every validation: only database constraints can
  # refuse it. Run inside a savepoint so that the example transaction survives.
  def save_skipping_validations(map)
    ActiveRecord::Base.transaction(requires_new: true) { map.save!(validate: false) }
  end

  def party_with_gm
    party = create(:party)
    gm = create(:user)
    create(:party_membership, :game_master, party: party, user: gm)
    [ party, gm ]
  end

  def add_player(party)
    create(:party_membership, :player, party: party).user
  end
end

RSpec.configure { |config| config.include MapStateHelpers, type: :map_model }

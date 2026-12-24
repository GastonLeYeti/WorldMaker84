// Geometry of the area attacks on the square grid, to draw them: outlines,
// pictograms, directions. Pure functions: a cell is { x, y }, y grows
// downwards, and a diagonal step counts for one cell. What an attack really
// touches comes from the server (Rules::AreaShapes).

// The eight directions, clockwise from north.
export const DIRECTIONS = [
  { name: "n", dx: 0, dy: -1 },
  { name: "ne", dx: 1, dy: -1 },
  { name: "e", dx: 1, dy: 0 },
  { name: "se", dx: 1, dy: 1 },
  { name: "s", dx: 0, dy: 1 },
  { name: "sw", dx: -1, dy: 1 },
  { name: "w", dx: -1, dy: 0 },
  { name: "nw", dx: -1, dy: -1 },
]

// Offsets of every cell within +reach+ of the centre, the centre included.
function square(reach) {
  const side = Array.from({ length: 2 * reach + 1 }, (_, index) => index - reach)
  return side.flatMap((dy) => side.map((dx) => ({ dx, dy })))
}

// Number of grid steps between the centre and an offset (diagonal = 1 cell).
const steps = ({ dx, dy }) => Math.max(Math.abs(dx), Math.abs(dy))

// Straight distance rounded to a whole cell: what makes a circle look round.
const roundedDistance = ({ dx, dy }) => Math.round(Math.hypot(dx, dy))

// True when an offset stands in the wedge opened towards +direction+. At step k
// the wedge is 2k - 1 cells wide, straight ahead as well as on a diagonal.
function inWedge(offset, direction) {
  if (steps(offset) === 0) return false
  if (direction.dx !== 0 && direction.dy !== 0) return offset.dx * direction.dx > 0 && offset.dy * direction.dy > 0
  const ahead = offset.dx * direction.dx + offset.dy * direction.dy
  const aside = Math.abs(offset.dx * direction.dy) + Math.abs(offset.dy * direction.dx)
  return ahead > aside
}

// Shapes by name. +anchor+: "target" is laid on an aimed cell, "origin" starts
// from the attacker towards a direction (its size is then its range).
export const SHAPES = {
  cell: { anchor: "target", sizes: [0], offsets: () => square(0) },
  cross: { anchor: "target", sizes: [1, 2, 3], offsets: (size) => square(size).filter(({ dx, dy }) => dx === 0 || dy === 0) },
  circle: { anchor: "target", sizes: [1, 2, 3], offsets: (size) => square(size).filter((offset) => roundedDistance(offset) <= size) },
  line: {
    anchor: "origin",
    sizes: [3, 5, 7],
    offsets: (size, { dx, dy }) => Array.from({ length: size }, (_, index) => ({ dx: dx * (index + 1), dy: dy * (index + 1) })),
  },
  cone: { anchor: "origin", sizes: [2, 3, 4], offsets: (size, direction) => square(size).filter((offset) => inWedge(offset, direction)) },
}

export const directionNamed = (name) => DIRECTIONS.find((direction) => direction.name === name)

// Distance on the grid between two cells, the diagonal counting for one.
export function gridDistance(from, to) {
  return steps({ dx: to.x - from.x, dy: to.y - from.y })
}

// Name of the direction closest to +target+ seen from +origin+; null on the
// origin itself, where no direction exists.
export function directionTowards(origin, target) {
  if (gridDistance(origin, target) === 0) return null
  const eighths = Math.round(Math.atan2(target.x - origin.x, origin.y - target.y) / (Math.PI / 4))
  return DIRECTIONS[(eighths + 8) % 8].name
}

// Name of the direction +turns+ eighths of a turn clockwise from +name+.
export function rotate(name, turns) {
  const index = DIRECTIONS.findIndex((direction) => direction.name === name)
  return DIRECTIONS[(index + turns + 8) % 8].name
}

// Every cell within +range+ of +origin+: the square the grid distance draws.
export function cellsInRange(origin, range) {
  return square(range).map(({ dx, dy }) => ({ x: origin.x + dx, y: origin.y + dy }))
}

// What an attack does on the board: the aimed cell, whether it is in range, how
// far the weapon reaches and the cells it touches (none when out of range).
// +touched+(aim, direction) gives these cells: the server computes them, walls
// included; nothing here does.
export function resolveZone({ shape, size, origin, aim, direction, range, touched }) {
  const heading = directionNamed(direction)
  const fromOrigin = SHAPES[shape].anchor === "origin"
  const target = fromOrigin ? { x: origin.x + heading.dx * size, y: origin.y + heading.dy * size } : aim
  const reach = fromOrigin ? size : range
  const inRange = gridDistance(origin, target) <= reach
  return { aim: target, reach, inRange, cells: inRange ? touched(target, direction) : [] }
}

export const cellKey = ({ x, y }) => `${x},${y}`

// The cell of a pair [x, y], as the server sends it.
export const toCell = ([x, y]) => ({ x, y })

const clamp = (value, high) => Math.min(high, Math.max(0, value))

// The cell of the map closest to +cell+.
export const clampCell = ({ x, y }, map) => ({ x: clamp(x, map.width - 1), y: clamp(y, map.height - 1) })

// Cell of the board under a pointer event; the board is the current target.
export function cellAt(event, side, map) {
  const box = event.currentTarget.getBoundingClientRect()
  return clampCell({ x: Math.floor((event.clientX - box.left) / side), y: Math.floor((event.clientY - box.top) / side) }, map)
}

export const onMap = (map) => ({ x, y }) => x >= 0 && y >= 0 && x < map.width && y < map.height

// Pawns standing on a touched cell.
export function touchedTokens(tokens, cells) {
  const touched = new Set(cells.map(cellKey))
  return tokens.filter((token) => touched.has(cellKey(token)))
}

// SVG path of the whole map with a hole on each of the +cells+ (evenodd).
export function holedPath(map, cells, side) {
  const unique = new Map(cells.map((cell) => [cellKey(cell), cell]))
  const holes = [...unique.values()].map(({ x, y }) => `M${x * side} ${y * side}h${side}v${side}h${-side}z`)
  return `M0 0H${map.width * side}V${map.height * side}H0z${holes.join("")}`
}

// SVG path of the outline of a set of cells: the edges no neighbour shares.
export function outlinePath(cells, side) {
  const inside = new Set(cells.map(cellKey))
  const free = (x, y) => !inside.has(cellKey({ x, y }))
  return cells
    .flatMap(({ x, y }) => [
      free(x, y - 1) && `M${x * side} ${y * side}h${side}`,
      free(x, y + 1) && `M${x * side} ${(y + 1) * side}h${side}`,
      free(x - 1, y) && `M${x * side} ${y * side}v${side}`,
      free(x + 1, y) && `M${(x + 1) * side} ${y * side}v${side}`,
    ])
    .filter(Boolean)
    .join("")
}

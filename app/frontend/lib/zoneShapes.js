// Geometry of the area attacks on the square grid. Pure functions: a cell is
// { x, y }, y grows downwards, and a diagonal step counts for one cell.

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
  ring: { anchor: "target", sizes: [1, 2, 3], offsets: (size) => square(size).filter((offset) => roundedDistance(offset) === size) },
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
export function resolveZone({ shape, size, origin, aim, direction, range }) {
  const { anchor, offsets } = SHAPES[shape]
  const heading = directionNamed(direction)
  const fromOrigin = anchor === "origin"
  const target = fromOrigin ? { x: origin.x + heading.dx * size, y: origin.y + heading.dy * size } : aim
  const reach = fromOrigin ? size : range
  const inRange = gridDistance(origin, target) <= reach
  const centre = fromOrigin ? origin : target
  const cells = inRange ? offsets(size, heading).map(({ dx, dy }) => ({ x: centre.x + dx, y: centre.y + dy })) : []
  return { aim: target, reach, inRange, cells }
}

export const cellKey = ({ x, y }) => `${x},${y}`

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

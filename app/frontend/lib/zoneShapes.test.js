import { describe, expect, it } from "vitest"
import { cellsInRange, directionTowards, DIRECTIONS, gridDistance, outlinePath, resolveZone, rotate, SHAPES } from "./zoneShapes"

const origin = { x: 10, y: 10 }

// Cells touched by a shape, aimed three cells to the right of the attacker.
function cellsOf(shape, size, direction = "e") {
  return resolveZone({ shape, size, origin, aim: { x: 13, y: 10 }, direction, range: 5 }).cells
}

const has = (cells, x, y) => cells.some((cell) => cell.x === x && cell.y === y)

describe("zone shapes", () => {
  it.each([
    ["cell", [1]],
    ["cross", [5, 9, 13]],
    ["circle", [9, 21, 37]],
    ["ring", [8, 12, 16]],
    ["line", [3, 5, 7]],
    ["cone", [4, 9, 16]],
  ])("%s touches the announced number of cells at each size", (shape, counts) => {
    expect(SHAPES[shape].sizes.map((size) => cellsOf(shape, size).length)).toEqual(counts)
  })

  it("rounds the corners of the circle from radius 2", () => {
    expect(has(cellsOf("circle", 1), 14, 11)).toBe(true)
    expect(has(cellsOf("circle", 2), 15, 12)).toBe(false)
    expect(has(cellsOf("circle", 2), 15, 11)).toBe(true)
  })

  it("spares the centre of the ring", () => {
    expect(has(cellsOf("ring", 1), 13, 10)).toBe(false)
  })

  it.each(["line", "cone"])("%s keeps its number of cells, its reach and spares the attacker in every direction", (shape) => {
    DIRECTIONS.forEach(({ name, dx, dy }) => {
      const cells = cellsOf(shape, 3, name)
      expect(cells).toHaveLength(shape === "line" ? 3 : 9)
      expect(has(cells, origin.x, origin.y)).toBe(false)
      expect(has(cells, origin.x + 3 * dx, origin.y + 3 * dy)).toBe(true)
      expect(Math.max(...cells.map((cell) => gridDistance(origin, cell)))).toBe(3)
    })
  })
})

describe("range", () => {
  it("counts a diagonal for one cell", () => {
    expect(gridDistance(origin, { x: 13, y: 7 })).toBe(3)
    expect(cellsInRange(origin, 2)).toHaveLength(25)
  })

  it("touches nothing when the aimed cell is out of range", () => {
    const zone = resolveZone({ shape: "circle", size: 1, origin, aim: { x: 16, y: 10 }, direction: "e", range: 5 })
    expect(zone).toMatchObject({ inRange: false, cells: [] })
  })
})

describe("directions", () => {
  it("finds the closest of the eight directions", () => {
    expect(directionTowards(origin, { x: 15, y: 11 })).toBe("e")
    expect(directionTowards(origin, { x: 7, y: 7 })).toBe("nw")
    expect(directionTowards(origin, origin)).toBeNull()
  })

  it("turns by eighths and wraps around", () => {
    expect(rotate("nw", 1)).toBe("n")
    expect(rotate("n", -1)).toBe("nw")
  })
})

describe("outlinePath", () => {
  it("draws only the edges no neighbour shares", () => {
    expect(outlinePath([{ x: 0, y: 0 }], 10).match(/M/g)).toHaveLength(4)
    expect(outlinePath([{ x: 0, y: 0 }, { x: 1, y: 0 }], 10).match(/M/g)).toHaveLength(6)
  })
})

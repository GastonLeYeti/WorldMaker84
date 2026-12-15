import { describe, expect, it } from "vitest"
import { edit, paintCell, redo, startHistory, undo } from "./mapEditing"

const map = () => ({ width: 3, height: 2, cells: [["empty", "empty", "empty"], ["empty", "wall", "empty"]], start_points: [[0, 0]] })

describe("paintCell", () => {
  it("sets the kind of the tool on the cell, without touching the original map", () => {
    const original = map()
    const painted = paintCell(original, 2, 0, "city")
    expect(painted.cells[0][2]).toBe("city")
    expect(original.cells[0][2]).toBe("empty")
  })

  it("erases a cell back to empty", () => {
    expect(paintCell(map(), 1, 1, "eraser").cells[1][1]).toBe("empty")
  })

  it("toggles a start point", () => {
    expect(paintCell(map(), 2, 1, "start").start_points).toEqual([[0, 0], [2, 1]])
    expect(paintCell(map(), 0, 0, "start").start_points).toEqual([])
  })

  it("returns the same map outside the grid, for an unknown tool or when nothing changes", () => {
    const original = map()
    expect(paintCell(original, 3, 0, "wall")).toBe(original)
    expect(paintCell(original, 0, -1, "wall")).toBe(original)
    expect(paintCell(original, 0, 0, "lava")).toBe(original)
    expect(paintCell(original, 1, 1, "wall")).toBe(original)
  })
})

describe("history", () => {
  it("records edits, undoes and redoes them", () => {
    const first = edit(startHistory(map()), 0, 1, "terrain")
    const second = edit(first, 2, 1, "building")
    expect(second.past).toHaveLength(2)
    const back = undo(second)
    expect(back.present.cells[1][2]).toBe("empty")
    expect(back.present.cells[1][0]).toBe("terrain")
    expect(redo(back).present.cells[1][2]).toBe("building")
  })

  it("does not record an edit that changes nothing, and forgets the undone edits after a new one", () => {
    const history = startHistory(map())
    expect(edit(history, 1, 1, "wall")).toBe(history)
    const undone = undo(edit(history, 0, 1, "terrain"))
    expect(undone.future).toHaveLength(1)
    expect(edit(undone, 2, 0, "city").future).toHaveLength(0)
  })

  it("leaves the history as it is when there is nothing to undo or redo", () => {
    const history = startHistory(map())
    expect(undo(history)).toBe(history)
    expect(redo(history)).toBe(history)
  })
})

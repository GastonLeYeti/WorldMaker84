import { act, fireEvent, render, screen } from "@testing-library/react"
import Konva from "konva"
import { afterEach, describe, expect, it } from "vitest"
import MapEditorStage from "./MapEditorStage"
import { labels } from "./combat/labels.fixture"

const CELL = 20
const map = () => ({ width: 4, height: 3, cells: Array.from({ length: 3 }, () => Array(4).fill("empty")) })
const stage = () => Konva.stages[Konva.stages.length - 1]

// Presses the middle of the cell (column, row) of the canvas.
function press(column, row) {
  act(() => {
    stage().setPointersPositions({ clientX: column * CELL + CELL / 2, clientY: row * CELL + CELL / 2 })
    stage().fire("click", { target: stage() })
  })
}

afterEach(() => { document.body.innerHTML = "" })

describe("MapEditorStage", () => {
  it("paints the pressed cell with the active tool", () => {
    render(<MapEditorStage initialMap={map()} cell={CELL} labels={labels.map_editor} />)
    fireEvent.click(screen.getByRole("button", { name: "Mur" }))
    press(2, 1)
    const walls = stage().find(".cell-wall")
    expect(walls).toHaveLength(1)
    expect([walls[0].x(), walls[0].y()]).toEqual([2 * CELL, CELL])
  })

  it("undoes and redoes the edits through the toolbar", () => {
    render(<MapEditorStage initialMap={map()} cell={CELL} labels={labels.map_editor} />)
    const undo = screen.getByRole("button", { name: "Annuler" })
    expect(undo.disabled).toBe(true)
    press(0, 0)
    expect(stage().find(".cell-terrain")).toHaveLength(1)
    fireEvent.click(undo)
    expect(stage().find(".cell-terrain")).toHaveLength(0)
    fireEvent.click(screen.getByRole("button", { name: "Rétablir" }))
    expect(stage().find(".cell-terrain")).toHaveLength(1)
  })
})

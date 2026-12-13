import { fireEvent, render, screen } from "@testing-library/react"
import { describe, expect, it, vi } from "vitest"
import { labels } from "./labels.fixture"
import MapEditorToolbar from "./MapEditorToolbar"

const L = labels.map_editor
const TOOLS = [["terrain", "Terrain"], ["wall", "Mur"], ["city", "Ville"], ["building", "Bâtiment"], ["start", "Départ"], ["eraser", "Gomme"]]

describe("MapEditorToolbar", () => {
  it.each(TOOLS)("shows %s as the only active tool when it is chosen", (tool, name) => {
    render(<MapEditorToolbar activeTool={tool} canUndo canRedo onSelect={() => {}} onUndo={() => {}} onRedo={() => {}} labels={L} />)
    expect(screen.getByRole("button", { name }).getAttribute("aria-pressed")).toBe("true")
    expect(screen.getAllByRole("button", { pressed: true })).toHaveLength(1)
  })

  it("reports the chosen tool", () => {
    const onSelect = vi.fn()
    render(<MapEditorToolbar activeTool="terrain" onSelect={onSelect} labels={L} />)
    fireEvent.click(screen.getByRole("button", { name: "Mur" }))
    expect(onSelect).toHaveBeenCalledWith("wall")
  })

  it("disables undo and redo on an empty history", () => {
    render(<MapEditorToolbar activeTool="terrain" canUndo={false} canRedo={false} onSelect={() => {}} labels={L} />)
    expect(screen.getByRole("button", { name: "Annuler" }).disabled).toBe(true)
    expect(screen.getByRole("button", { name: "Rétablir" }).disabled).toBe(true)
  })

  it("calls undo and redo", () => {
    const onUndo = vi.fn()
    const onRedo = vi.fn()
    render(<MapEditorToolbar activeTool="terrain" canUndo canRedo onSelect={() => {}} onUndo={onUndo} onRedo={onRedo} labels={L} />)
    fireEvent.click(screen.getByRole("button", { name: "Annuler" }))
    fireEvent.click(screen.getByRole("button", { name: "Rétablir" }))
    expect(onUndo).toHaveBeenCalledTimes(1)
    expect(onRedo).toHaveBeenCalledTimes(1)
  })
})

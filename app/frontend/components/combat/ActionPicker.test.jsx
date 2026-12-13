import { fireEvent, render, screen } from "@testing-library/react"
import { describe, expect, it, vi } from "vitest"
import ActionPicker from "./ActionPicker"
import { labels } from "./labels.fixture"

const actions = [
  { id: 1, name: "Arc long", rangeType: "targeted", range: 8, formula: "1d20 + 4" },
  { id: 2, name: "Boule de feu", rangeType: "area", range: 1, formula: "1d20 + 2", unavailableReason: "Aucune cible à portée" },
]

describe("ActionPicker", () => {
  it("shows the name, the range type, the range and the formula of each action", () => {
    render(<ActionPicker actions={actions} selectedId={1} onSelect={() => {}} labels={labels.action_picker} />)
    expect(screen.getByRole("button", { name: /Arc long/ }).getAttribute("aria-pressed")).toBe("true")
    expect(screen.getByText("Jet 1d20 + 4")).toBeTruthy()
    expect(screen.getByText("Portée 8 cases")).toBeTruthy()
    expect(screen.getByText("Portée 1 case")).toBeTruthy()
    expect(screen.getByText("Ciblée")).toBeTruthy()
    expect(screen.getByText("Zone")).toBeTruthy()
  })

  it("reports the choice of an available action", () => {
    const onSelect = vi.fn()
    render(<ActionPicker actions={actions} onSelect={onSelect} labels={labels.action_picker} />)
    fireEvent.click(screen.getByRole("button", { name: /Arc long/ }))
    expect(onSelect).toHaveBeenCalledWith(1)
  })

  it("keeps an unavailable action visible, disabled, with its written reason", () => {
    const onSelect = vi.fn()
    render(<ActionPicker actions={actions} onSelect={onSelect} labels={labels.action_picker} />)
    const button = screen.getByRole("button", { name: /Boule de feu/ })
    expect(button.disabled).toBe(true)
    expect(button.getAttribute("aria-describedby")).toBe(screen.getByText("Aucune cible à portée").id)
    fireEvent.click(button)
    expect(onSelect).not.toHaveBeenCalled()
  })

  it("says so when there is no action", () => {
    render(<ActionPicker actions={[]} onSelect={() => {}} labels={labels.action_picker} />)
    expect(screen.getByText("Aucune action disponible.")).toBeTruthy()
  })
})

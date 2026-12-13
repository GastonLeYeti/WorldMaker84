import { fireEvent, render, screen } from "@testing-library/react"
import { describe, expect, it, vi } from "vitest"
import CombatModeToggle from "./CombatModeToggle"
import { labels } from "./labels.fixture"

describe("CombatModeToggle", () => {
  it("disables Combat and writes the reason while combat is unavailable", () => {
    render(<CombatModeToggle mode="exploration" combatAvailable={false} reason="Le combat n'est pas encore disponible." onChange={() => {}} labels={labels.combat_mode} />)
    const combat = screen.getByRole("button", { name: "Combat" })
    expect(combat.disabled).toBe(true)
    expect(screen.getByRole("button", { name: "Exploration" }).getAttribute("aria-pressed")).toBe("true")
    const group = screen.getByRole("group", { name: "Mode de jeu" })
    expect(group.getAttribute("aria-describedby")).toBe(screen.getByText("Le combat n'est pas encore disponible.").id)
  })

  it("reports a switch to Combat once the server allows it, with no note", () => {
    const onChange = vi.fn()
    render(<CombatModeToggle mode="exploration" combatAvailable onChange={onChange} labels={labels.combat_mode} />)
    fireEvent.click(screen.getByRole("button", { name: "Combat" }))
    expect(onChange).toHaveBeenCalledWith("combat")
    expect(screen.getByRole("group", { name: "Mode de jeu" }).getAttribute("aria-describedby")).toBeNull()
  })

  it("shows Combat as the chosen mode", () => {
    render(<CombatModeToggle mode="combat" combatAvailable onChange={() => {}} labels={labels.combat_mode} />)
    expect(screen.getByRole("button", { name: "Combat" }).getAttribute("aria-pressed")).toBe("true")
  })
})

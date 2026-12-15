import { fireEvent, render, screen, within } from "@testing-library/react"
import { describe, expect, it, vi } from "vitest"
import InitiativeOrder from "./InitiativeOrder"
import { labels } from "./labels.fixture"

const L = labels.initiative_order
const people = [
  { id: 1, name: "Nessa", kind: "player", initiative: 19, current: true, hp: { current: 16, max: 20, state: null } },
  { id: 2, name: "Goule", kind: "hostile", initiative: 15, hp: { current: 9, max: 18, state: "wounded" } },
  { id: 3, name: "Braise", kind: "player", initiative: 12, tie: "t", hp: { current: 4, max: 22, state: "critical" } },
  { id: 4, name: "Kaelen", kind: "player", initiative: 12, tie: "t", hp: { current: 0, max: 20, state: "down" } },
]

describe("InitiativeOrder", () => {
  it("lists the round and the participants in the order received, marking the current turn", () => {
    render(<InitiativeOrder round={2} participants={people} labels={L} />)
    expect(screen.getByText("Round 2")).toBeTruthy()
    const rows = screen.getAllByRole("listitem")
    expect(rows.map((row) => row.textContent)).toEqual(expect.arrayContaining([expect.stringContaining("Nessa")]))
    expect(rows[0].getAttribute("aria-current")).toBe("step")
    expect(within(rows[0]).getByText(/Tour en cours/)).toBeTruthy()
    expect(rows[1].getAttribute("aria-current")).toBeNull()
    expect(screen.getByLabelText("Initiative 19")).toBeTruthy()
  })

  it("shows no hit points unless the game master view asks for them", () => {
    const { rerender } = render(<InitiativeOrder round={1} participants={people} labels={L} />)
    expect(screen.queryByRole("meter")).toBeNull()
    rerender(<InitiativeOrder round={1} participants={people} labels={L} showHp />)
    expect(screen.getAllByRole("meter")).toHaveLength(4)
    expect(screen.getByRole("meter", { name: "PV 9 sur 18" })).toBeTruthy()
    expect(screen.getByText("Blessé")).toBeTruthy()
    expect(screen.getByText("Critique")).toBeTruthy()
    expect(screen.getByText("À terre")).toBeTruthy()
  })

  it("never shows hit points on the TV, even when asked, and keeps the TV size", () => {
    const { container } = render(<InitiativeOrder round={1} participants={people} labels={L} showHp size="tv" onMove={() => {}} />)
    expect(screen.queryByRole("meter")).toBeNull()
    expect(screen.queryByRole("button")).toBeNull()
    expect(container.querySelector(".initiative-order--tv")).not.toBeNull()
    expect(container.querySelector(".initiative-order__total")).toBeNull()
  })

  it("flags a perfect tie and lets the game master reorder the tied pair only", () => {
    const onMove = vi.fn()
    render(<InitiativeOrder round={1} participants={people} labels={L} onMove={onMove} />)
    expect(screen.getAllByText("Égalité")).toHaveLength(2)
    expect(screen.getByText(L.tie_hint)).toBeTruthy()
    expect(screen.getByRole("button", { name: "Passer Braise avant" }).disabled).toBe(true)
    fireEvent.click(screen.getByRole("button", { name: "Passer Braise après" }))
    expect(onMove).toHaveBeenCalledWith(3, "later")
    expect(screen.getByRole("button", { name: "Passer Kaelen avant" }).disabled).toBe(false)
    expect(screen.getByRole("button", { name: "Passer Kaelen après" }).disabled).toBe(true)
  })

  it("offers no reordering without a handler", () => {
    render(<InitiativeOrder round={1} participants={people} labels={L} />)
    expect(screen.queryByRole("button")).toBeNull()
  })

  it("says so when nobody fights", () => {
    render(<InitiativeOrder round={1} participants={[]} labels={L} />)
    expect(screen.getByText("Aucun participant.")).toBeTruthy()
  })
})

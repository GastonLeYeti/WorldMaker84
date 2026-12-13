import { render, screen, within } from "@testing-library/react"
import { describe, expect, it } from "vitest"
import ActionEconomy from "./ActionEconomy"
import { labels } from "./labels.fixture"

describe("ActionEconomy", () => {
  it("writes whether each of the three actions is available or used", () => {
    render(<ActionEconomy available={{ action: false, bonus: true, reaction: true }} labels={labels.action_economy} />)
    const items = screen.getAllByRole("listitem")
    expect(items).toHaveLength(3)
    expect(within(items[0]).getByText("Action")).toBeTruthy()
    expect(within(items[0]).getByText("Utilisée")).toBeTruthy()
    expect(within(items[1]).getByText("Action bonus")).toBeTruthy()
    expect(within(items[1]).getByText("Disponible")).toBeTruthy()
    expect(within(items[2]).getByText("Réaction")).toBeTruthy()
  })

  it("treats a missing type as used", () => {
    render(<ActionEconomy available={{}} labels={labels.action_economy} />)
    expect(screen.getAllByText("Utilisée")).toHaveLength(3)
  })
})

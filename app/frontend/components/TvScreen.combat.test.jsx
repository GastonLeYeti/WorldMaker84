// TV screen during a combat: the initiative band follows combat_updated
// (names, order, current, round), the visible creatures are drawn on the map.
import { act, render, screen } from "@testing-library/react"
import Konva from "konva"
import { afterEach, describe, expect, it, vi } from "vitest"
import TvScreen from "./TvScreen"
import { labels as diceLabels } from "./dice/diceTestKit"
import { labels as combatLabels } from "./combat/labels.fixture"

vi.mock("@rails/actioncable", () => ({
  createConsumer: vi.fn(() => ({ subscriptions: { create: () => ({ unsubscribe() {} }) }, disconnect() {} })),
}))

const labels = {
  ending_soon: "Fin du mode TV dans 1 h", waiting: "En attente", stage: "Carte",
  header: { mode: "Mode de jeu", combat: "Combat", exploration: "Exploration" },
  dice: diceLabels, initiative: combatLabels.initiative_order,
}
const MAP = { width: 5, height: 3, cells: Array.from({ length: 3 }, () => Array(5).fill("empty")) }
const band = (current) => ({ round: 2, participants: [{ id: 1, name: "Alia", kind: "player", current: current === 1 }, { id: 2, name: "Loup des brumes 1", kind: "hostile", current: current === 2 }] })

function setup(extra = {}) {
  let handlers = {}
  const consumer = { subscriptions: { create: (_id, callbacks) => ((handlers = callbacks), { unsubscribe() {} }) }, disconnect() {} }
  render(<TvScreen partyId={42} labels={labels} createCable={() => consumer} />)
  act(() => handlers.received({ event: "initial_state", party: { name: "Ys", mode: "exploration" }, map: MAP, tokens: [], rolls: [], ...extra }))
  return (message) => act(() => handlers.received(message))
}

const creaturePawns = () => Konva.stages.at(-1).find(".token").filter((node) => String(node.getAttr("tokenId")).startsWith("creature-"))

afterEach(() => { document.body.innerHTML = "" })

describe("TV screen during a combat", () => {
  it("shows the band when a combat starts, follows the turn, and removes it at the end", () => {
    const send = setup()
    expect(screen.queryByText("Round 2")).toBeNull()

    expect(screen.getByText("Exploration")).toBeTruthy()
    send({ event: "combat_updated", initiative: band(1) })
    expect(screen.getByText("Round 2")).toBeTruthy()
    expect(screen.getByText("Combat")).toBeTruthy()
    expect(document.querySelector("[aria-current='step']").textContent).toContain("Alia")

    send({ event: "combat_updated", initiative: band(2) })
    expect(document.querySelector("[aria-current='step']").textContent).toContain("Loup des brumes 1")

    send({ event: "combat_updated", initiative: null })
    expect(screen.queryByText("Round 2")).toBeNull()
  })

  it("draws the visible creature instances, updated by creature_tokens_updated and fog_updated", () => {
    const send = setup({ creature_tokens: [{ id: 5, x: 1, y: 1, label: "Loup des brumes 1" }] })
    expect(creaturePawns()).toHaveLength(1)
    send({ event: "creature_tokens_updated", creature_tokens: [] })
    expect(creaturePawns()).toHaveLength(0)
    send({ event: "fog_updated", map: MAP, tokens: [], creature_tokens: [{ id: 6, x: 2, y: 1, label: "Goule 1" }] })
    expect(creaturePawns()).toHaveLength(1)
  })
})

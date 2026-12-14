// Acceptance (fog of war), TV side of rule 7: the screen applies exactly the
// fog of the players. Contract: app/frontend/components/MapIsland.fog.test.jsx
// (map `{ width, height, cells, fog }`, Konva nodes `fog-unseen` and
// `fog-seen`) and spec/support/fog_of_war_helpers.rb (`fog_updated`
// `{ event, map, tokens }` on the screen stream).
import { act, render } from "@testing-library/react"
import Konva from "konva"
import { afterEach, describe, expect, it, vi } from "vitest"
import TvScreen from "./TvScreen"
import { labels as diceLabels } from "./dice/diceTestKit"

vi.mock("@rails/actioncable", () => ({
  createConsumer: vi.fn(() => ({ subscriptions: { create: () => ({ unsubscribe() {} }) }, disconnect() {} })),
}))

const labels = {
  ending_soon: "Fin du mode TV dans 1 h",
  header: { mode: "Mode de jeu", combat: "Combat", exploration: "Exploration" },
  dice: diceLabels,
}

function fakeCable() {
  const handlers = {}
  const consumer = {
    subscriptions: { create: vi.fn((_id, callbacks) => { Object.assign(handlers, callbacks); return { unsubscribe: vi.fn() } }) },
    disconnect: vi.fn(),
  }
  return { handlers, createCable: () => consumer }
}

// 4 x 2: column 0 visible, column 1 seen, columns 2-3 unseen.
function foggedMap(states = ["visible", "seen", "unseen", "unseen"]) {
  const fog = [states, states].map((row) => [...row])
  const cells = fog.map((row) => row.map((state) => (state === "unseen" ? null : "empty")))
  return { width: 4, height: 2, cells, fog }
}

function setup(map = foggedMap(), tokens = [{ id: 7, x: 0, y: 0, label: "Ysolde" }]) {
  const cable = fakeCable()
  render(<TvScreen partyId={42} labels={labels} createCable={cable.createCable} />)
  act(() => cable.handlers.received({ event: "initial_state", party: { name: "Ys", mode: "exploration" }, map, tokens, rolls: [] }))
  return cable
}

const stage = () => Konva.stages[Konva.stages.length - 1]
const count = (name) => stage().find(`.${name}`).length

afterEach(() => {
  Konva.stages.slice().forEach((konvaStage) => konvaStage.destroy())
  document.body.innerHTML = ""
})

describe("TV screen: fog of war", () => {
  it("draws the same fog as the players: opaque on unseen cells, greyed on seen cells", () => {
    setup()

    expect(count("fog-unseen")).toBe(4)
    expect(count("fog-seen")).toBe(2)
  })

  it("replaces the fog and the pawns on fog_updated", () => {
    const cable = setup()

    act(() =>
      cable.handlers.received({
        event: "fog_updated",
        map: foggedMap(["seen", "seen", "visible", "unseen"]),
        tokens: [{ id: 8, x: 2, y: 1, label: "Brannoc" }],
      }),
    )

    expect(count("fog-unseen")).toBe(2)
    expect(count("fog-seen")).toBe(4)
    expect(stage().find(".token").map((node) => node.getAttr("tokenId"))).toEqual([8])
  })
})

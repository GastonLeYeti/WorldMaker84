// Acceptance (TV screen data: header, public map and pawns, roll band), browser side.
//
// Contract asked of the developer (the names are fixed here):
// - TvScreen keeps its props (`partyId`, `labels`, `createCable`). `labels` also
//   carries `header` ({ mode, combat, exploration }, texts of TvHeader) and
//   `dice` (the `library_dice` texts of TvRollBand); `ending_soon` as before;
// - on `{ event: "initial_state", party: { name, mode }, map?, tokens?, rolls }`
//   it renders TvHeader (name, mode), the map read only (the react-konva
//   Stage of the map island, pawns drawn as nodes named `token`, `tokenId` =
//   pawn id, no controls, no list of buttons) and TvRollBand;
// - `rolls` entries and `dice_rolled` events: { id, mode, author,
//   composition, modifier, dice: [{ sides, value, kept }], total, critical, ... };
//   the band shows the author, the total, at most 10 entries, newest first;
// - `token_moved` { token_id, x, y } moves a pawn; `map_published` and
//   `map_updated` { map, tokens } replace the map and the pawns;
// - nothing is ever sent on the socket; no focusable element at all.
import { act, render, screen } from "@testing-library/react"
import { readFileSync } from "node:fs"
import { join } from "node:path"
import process from "node:process"
import Konva from "konva"
import { afterEach, describe, expect, it, vi } from "vitest"
import TvScreen from "./TvScreen"
import { labels as diceLabels } from "./dice/diceTestKit"
import { labels as combatLabels } from "./combat/labels.fixture"

vi.mock("@rails/actioncable", () => ({
  createConsumer: vi.fn(() => ({ subscriptions: { create: () => ({ unsubscribe() {} }) }, disconnect() {} })),
}))

const labels = {
  ending_soon: "Fin du mode TV dans 1 h",
  header: { mode: "Mode de jeu", combat: "Combat", exploration: "Exploration" },
  dice: diceLabels,
}
const FOCUSABLE = "button, a[href], input, select, textarea, [tabindex]:not([tabindex='-1']), [contenteditable]"

function fakeCable() {
  const handlers = {}
  const subscription = { perform: vi.fn(), send: vi.fn(), unsubscribe: vi.fn() }
  const consumer = {
    subscriptions: { create: vi.fn((_id, callbacks) => { Object.assign(handlers, callbacks); return subscription }) },
    send: vi.fn(),
    disconnect: vi.fn(),
  }
  return { consumer, handlers, subscription, createCable: () => consumer }
}

const cells = (w, h) => Array.from({ length: h }, () => Array.from({ length: w }, () => "empty"))
const MAP = { width: 5, height: 3, cells: cells(5, 3) }
const TOKENS = [{ id: 7, x: 0, y: 2, label: "Aldric" }, { id: 8, x: 3, y: 1, label: "Brune" }]
const roll = (id, author = "Maelle", total = 10 + id) => ({
  event: "dice_rolled", id, mode: "virtual", author, author_dice_style: { color: "accent", finish: "mat" },
  composition: [{ sides: 20, count: 1 }], modifier: 0, advantage: "none", advantage_sides: null,
  dice: [{ sides: 20, value: total, kept: true }], total, critical: null, created_at: "2026-12-01T10:00:00Z",
})
const initial = (extra = {}) => ({
  event: "initial_state", party: { name: "Les Brumes d'Ys", mode: "exploration" }, map: MAP, tokens: TOKENS, rolls: [], ...extra,
})

function setup(state = initial()) {
  const cable = fakeCable()
  const view = render(<TvScreen partyId={42} labels={labels} createCable={cable.createCable} />)
  act(() => cable.handlers.received(state))
  return { cable, ...view }
}

const stage = () => Konva.stages[Konva.stages.length - 1]
const pawn = (id) => stage().find(".token").find((node) => node.getAttr("tokenId") === id)

afterEach(() => { document.body.innerHTML = "" })

describe("TV screen data: header", () => {
  it("shows the party name as the page heading and the mode in words (TvHeader)", () => {
    const { container } = setup()

    expect(screen.getByRole("heading", { level: 1 }).textContent).toBe("Les Brumes d'Ys")
    expect(container.querySelector(".tv-header")).not.toBeNull()
    expect(screen.getByText("Exploration")).toBeTruthy()
  })
})

describe("TV screen data: public map and pawns, read only", () => {
  it("draws the grid and one pawn per token received", () => {
    setup()

    expect(stage().find(".grid")).toHaveLength(1)
    expect(stage().find(".token")).toHaveLength(2)
    expect(stage().find("Text").map((t) => t.text())).toEqual(expect.arrayContaining(["Aldric", "Brune"]))
  })

  it("makes no pawn draggable and holds no control nor focusable element", () => {
    const { container } = setup()

    stage().find(".token").forEach((node) => expect(node.draggable()).toBe(false))
    expect(container.querySelectorAll(FOCUSABLE)).toHaveLength(0)
    expect(screen.queryAllByRole("button")).toHaveLength(0)
  })

  it("draws no map when none is published (no map key)", () => {
    const { container } = setup({ event: "initial_state", party: { name: "Valmorne", mode: "exploration" }, rolls: [] })

    expect(container.querySelector("canvas")?.width ?? 0).toBeLessThanOrEqual(1)
    expect(Konva.stages.length === 0 || stage().find(".grid").length === 0).toBe(true)
  })

  it("moves a pawn on token_moved", () => {
    const { cable } = setup()
    const before = { x: pawn(7).x(), y: pawn(7).y() }

    act(() => cable.handlers.received({ event: "token_moved", token_id: 7, x: 4, y: 0 }))

    expect(pawn(7).x()).not.toBe(before.x)
    expect(pawn(7).y()).not.toBe(before.y)
  })

  it("replaces the map and the pawns on map_published", () => {
    const { cable } = setup({ event: "initial_state", party: { name: "V", mode: "exploration" }, rolls: [] })

    act(() => cable.handlers.received({ event: "map_published", map: MAP, tokens: TOKENS }))

    expect(stage().find(".grid")).toHaveLength(1)
    expect(stage().find(".token")).toHaveLength(2)
  })

  it("replaces the pawns on map_updated", () => {
    const { cable } = setup()

    act(() => cable.handlers.received({ event: "map_updated", map: MAP, tokens: [TOKENS[0]] }))

    expect(stage().find(".token")).toHaveLength(1)
  })
})

describe("TV screen data: roll band", () => {
  it("shows the rolls of the initial state with author and total (TvRollBand)", () => {
    const { container } = setup(initial({ rolls: [roll(1, "Maelle", 17)] }))

    expect(container.querySelector(".tv-band")).not.toBeNull()
    expect(screen.getByText("Maelle")).toBeTruthy()
    expect(screen.getByText("17")).toBeTruthy()
  })

  it("adds a roll on dice_rolled", () => {
    const { cable } = setup()

    act(() => cable.handlers.received(roll(2, "Brune", 9)))

    expect(screen.getByText("Brune")).toBeTruthy()
  })

  it("keeps 10 rolls at most, dropping the oldest", () => {
    const { cable, container } = setup(initial({ rolls: Array.from({ length: 10 }, (_, i) => roll(i + 1, `Auteur${i + 1}`)) }))

    act(() => cable.handlers.received(roll(11, "Auteur11")))

    expect(container.querySelectorAll(".dice-history__row")).toHaveLength(10)
    expect(screen.queryByText("Auteur1")).toBeNull()
    expect(screen.getByText("Auteur11")).toBeTruthy()
  })

  it("shows neither Defense nor verdict, even when a message carries them", () => {
    const { cable, container } = setup()

    act(() => cable.handlers.received({ ...roll(3, "Aldric", 15), defense: 14, verdict: "hit" }))

    expect(container.textContent).not.toMatch(/Défense|Touché|Raté|hit/)
  })

  it("ignores a repeated roll id", () => {
    const { cable, container } = setup(initial({ rolls: [roll(1)] }))

    act(() => cable.handlers.received(roll(1)))

    expect(container.querySelectorAll(".dice-history__row")).toHaveLength(1)
  })
})

describe("TV screen data: large print and receive only", () => {
  it("uses the TV classes of the library, whose text is 24 px or more", () => {
    const { container } = setup(initial({ rolls: [roll(1)] }))
    const tokens = readFileSync(join(process.cwd(), "app/assets/stylesheets/tokens.css"), "utf8")
    const dice = readFileSync(join(process.cwd(), "app/assets/stylesheets/dice.css"), "utf8")

    expect(container.querySelector(".dice-history--tv")).not.toBeNull()
    expect(Number(tokens.match(/--t4:\s*(\d+)px/)[1])).toBeGreaterThanOrEqual(24)
    expect(dice).toMatch(/\.dice-history--tv \.dice-history__row\s*{[^}]*font-size:\s*var\(--t[45]\)/)
  })

  it("never sends anything on the socket", () => {
    const { cable } = setup(initial({ rolls: [roll(1)] }))

    act(() => cable.handlers.received(roll(2)))
    act(() => cable.handlers.received({ event: "token_moved", token_id: 7, x: 1, y: 1 }))

    expect(cable.subscription.perform).not.toHaveBeenCalled()
    expect(cable.subscription.send).not.toHaveBeenCalled()
    expect(cable.consumer.send).not.toHaveBeenCalled()
  })
})

describe("TV screen data: turn order beside the map", () => {
  const order = { round: 2, participants: [
    { id: 1, name: "Maëlle", kind: "player", initiative: 17, current: true, hp: { current: 18, max: 20 } },
    { id: 2, name: "Loup des brumes", kind: "hostile", initiative: 14 },
  ] }

  function setupWithOrder(state) {
    const cable = fakeCable()
    const view = render(<TvScreen partyId={42} labels={{ ...labels, initiative: combatLabels.initiative_order }} createCable={cable.createCable} />)
    act(() => cable.handlers.received(state))
    return view
  }

  it("lists the names and the order the server sent, never the scores nor the hit points", () => {
    const { container } = setupWithOrder(initial({ initiative: order }))

    const band = container.querySelector(".tv-screen__side .initiative-order")
    expect(band.textContent).toContain("Maëlle")
    expect(band.textContent).toContain("Loup des brumes")
    expect(band.textContent).not.toContain("18")
    expect(band.textContent).not.toContain("17")
    expect(band.textContent).not.toContain("14")
    expect(band.querySelector(".initiative-order__total")).toBeNull()
    expect(container.querySelector(".tv-screen__side--ordered")).not.toBeNull()
  })

  it("shows no turn order when the server sent none", () => {
    const { container } = setupWithOrder(initial())

    expect(container.querySelector(".initiative-order")).toBeNull()
    expect(container.querySelector(".tv-screen__side--ordered")).toBeNull()
    expect(container.querySelector(".tv-screen__side .dice-history")).not.toBeNull()
  })
})

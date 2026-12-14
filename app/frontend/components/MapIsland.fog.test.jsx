// Acceptance (fog of war: three states per cell, shared vision of the online
// players, server-side filtering), browser side: rule 7.
//
// Contract asked of the developer (the names are fixed here; the server side
// is in spec/support/fog_of_war_helpers.rb):
// - a player map is `{ width, height, cells, fog }`: cells[y][x] is the kind,
//   or null for a never seen cell; fog[y][x] is "unseen" | "seen" | "visible".
//   A game master map has no `fog` (no fog at all for the game master);
// - MapCanvas draws one Konva Rect named `fog-unseen` per unseen cell (opaque
//   fog) and one named `fog-seen` per seen cell (greyed), each placed at
//   (x * cell, y * cell) with the size of a cell, none on a visible cell; their colours come from the custom properties of tokens.css (as the
//   other shapes), never literal. The island computes no visibility: it draws
//   the states the server sent;
// - the state is also given to assistive technologies on the map element: the
//   region named `labels.region` has an accessible description
//   (aria-describedby) holding `labels.fog_summary` with `%{visible}`,
//   `%{seen}` and `%{unseen}` replaced by the number of cells in each state.
//   No such description without fog (game master);
// - `{ event: "fog_updated", map, tokens }` replaces the map and the pawns
//   (pawn: id, x, y, label, no `mine`): a pawn missing from it leaves the
//   canvas and the list; a pawn that was `mine` in the initial state stays
//   the user's own (movable) when it comes back in a fog_updated.
import { act, render, screen, within } from "@testing-library/react"
import { readFileSync } from "node:fs"
import { join } from "node:path"
import Konva from "konva"
import { afterEach, describe, expect, it, vi } from "vitest"
import MapIsland from "./MapIsland"

vi.mock("@rails/actioncable", () => ({
  createConsumer: () => ({
    subscriptions: { create: () => ({ perform() {}, send() {}, unsubscribe() {} }) },
    send() {},
    disconnect() {},
  }),
}))

const PARTY_ID = 42

const labels = {
  region: "Carte de la partie",
  token_list: "Pions sur la carte",
  token_cell: "%{label} : colonne %{x}, ligne %{y}",
  move_refused: "Déplacement refusé.",
  fog_summary: "%{visible} cases visibles, %{seen} cases déjà vues, %{unseen} cases jamais vues",
}

// A 6 x 3 player map: column 0-1 visible, column 2-3 seen, column 4-5 unseen.
function foggedMap() {
  const fog = Array.from({ length: 3 }, () => ["visible", "visible", "seen", "seen", "unseen", "unseen"])
  const cells = fog.map((row) => row.map((state) => (state === "unseen" ? null : "empty")))
  cells[0][1] = "wall"
  cells[1][2] = "terrain"
  return { width: 6, height: 3, cells, fog }
}

const PLAYER_TOKENS = [
  { id: 901, x: 0, y: 1, label: "Ysolde", mine: true },
  { id: 903, x: 1, y: 2, label: "Cendrine", mine: false },
]

function fakeCable() {
  const handlers = {}
  const subscription = { perform: vi.fn(), send: vi.fn(), unsubscribe: vi.fn() }
  const consumer = {
    subscriptions: {
      create: vi.fn((_identifier, callbacks) => {
        Object.assign(handlers, callbacks)
        return subscription
      }),
    },
    send: vi.fn(),
    disconnect: vi.fn(),
  }
  return { consumer, handlers, subscription, createCable: () => consumer }
}

function mountIsland({ role, initialState }) {
  const cable = fakeCable()
  const view = render(<MapIsland partyId={PARTY_ID} role={role} labels={labels} createCable={cable.createCable} />)
  act(() => cable.handlers.connected?.())
  act(() => cable.handlers.received(initialState))
  return { ...cable, ...view }
}

const mountPlayer = () =>
  mountIsland({ role: "player", initialState: { event: "initial_state", map: foggedMap(), tokens: PLAYER_TOKENS } })

function mountGm() {
  const map = foggedMap()
  const cells = map.cells.map((row) => row.map((kind) => kind ?? "empty"))
  return mountIsland({
    role: "gm",
    initialState: { event: "initial_state", map: { width: 6, height: 3, cells, start_points: [] }, tokens: PLAYER_TOKENS.map(({ id, x, y, label }) => ({ id, x, y, label })) },
  })
}

function stage() {
  const stages = Konva.stages
  expect(stages.length).toBeGreaterThan(0)
  return stages[stages.length - 1]
}

const nodes = (name) => stage().find(`.${name}`)
const cellOf = (node, size) => [Math.round(node.x() / size), Math.round(node.y() / size)]
const tokenIds = () => nodes("token").map((node) => node.getAttr("tokenId"))
const listIds = () =>
  [...screen.getByRole("list", { name: labels.token_list }).querySelectorAll("[data-token-id]")].map((item) =>
    Number(item.getAttribute("data-token-id")),
  )

function regionDescription() {
  const region = screen.getByRole("region", { name: labels.region })
  const ids = (region.getAttribute("aria-describedby") || "").split(/\s+/).filter(Boolean)
  return ids.map((id) => document.getElementById(id)?.textContent ?? "").join(" ")
}

afterEach(() => {
  Konva.stages.slice().forEach((konvaStage) => konvaStage.destroy())
  document.documentElement.removeAttribute("style")
})

describe("MapIsland — fog of war (rule 7)", () => {
  it("draws an opaque fog node on each never seen cell and a greyed node on each seen cell", () => {
    mountPlayer()

    expect(nodes("fog-unseen")).toHaveLength(6)
    expect(nodes("fog-seen")).toHaveLength(6)
  })

  it("puts no fog node on a visible cell", () => {
    mountPlayer()
    expect(nodes("fog-unseen").length).toBeGreaterThan(0)
    const size = nodes("fog-unseen")[0].width()
    const fogged = [...nodes("fog-unseen"), ...nodes("fog-seen")].map((node) => cellOf(node, size)[0])

    expect(fogged.every((column) => column >= 2)).toBe(true)
  })

  it("draws the fog nodes over the right cells: seen on columns 2-3, unseen on columns 4-5", () => {
    mountPlayer()
    expect(nodes("fog-unseen").length).toBeGreaterThan(0)
    const size = nodes("fog-unseen")[0].width()

    expect(new Set(nodes("fog-seen").map((node) => cellOf(node, size)[0]))).toEqual(new Set([2, 3]))
    expect(new Set(nodes("fog-unseen").map((node) => cellOf(node, size)[0]))).toEqual(new Set([4, 5]))
  })

  it("draws nothing of a cell the server did not describe (null kind)", () => {
    mountPlayer()

    expect(nodes("cell-wall")).toHaveLength(1)
    expect(nodes("cell-terrain")).toHaveLength(1)
  })

  it("draws no fog at all for the game master", () => {
    mountGm()

    expect(nodes("fog-unseen")).toHaveLength(0)
    expect(nodes("fog-seen")).toHaveLength(0)
  })

  it("gives the three states to assistive technologies on the map region, not by colour alone", () => {
    mountPlayer()

    expect(regionDescription()).toContain("6 cases visibles, 6 cases déjà vues, 6 cases jamais vues")
  })

  it("gives the game master no fog description", () => {
    mountGm()

    expect(regionDescription()).not.toMatch(/cases visibles|déjà vues|jamais vues/)
  })

  it("colours the fog with design system tokens only (tokens.css custom properties)", () => {
    const css = readFileSync(join(process.cwd(), "app/assets/stylesheets/tokens.css"), "utf8")
    const names = [...new Set([...css.matchAll(/(--[a-z0-9-]+)\s*:/g)].map((match) => match[1]))]
    const sentinels = new Set()
    names.forEach((name, index) => {
      const value = `#${(index + 1).toString(16).padStart(6, "0")}`
      document.documentElement.style.setProperty(name, value)
      sentinels.add(value)
    })

    mountPlayer()

    const colours = [...nodes("fog-unseen"), ...nodes("fog-seen")]
      .flatMap((shape) => [shape.fill(), shape.stroke()])
      .filter((colour) => typeof colour === "string" && colour !== "")
    expect(colours.length).toBeGreaterThan(0)
    expect(colours.filter((colour) => !sentinels.has(colour.trim().toLowerCase()))).toEqual([])
  })
})

describe("MapIsland — fog_updated (rule 6, browser side)", () => {
  it("replaces the fog and the description when the server sends a new state", () => {
    const { handlers } = mountPlayer()
    const map = foggedMap()
    map.fog = map.fog.map((row) => row.map((state) => (state === "unseen" ? "seen" : state)))
    map.cells = map.cells.map((row) => row.map((kind) => kind ?? "empty"))

    act(() => handlers.received({ event: "fog_updated", map, tokens: [{ id: 901, x: 0, y: 1, label: "Ysolde" }] }))

    expect(nodes("fog-unseen")).toHaveLength(0)
    expect(nodes("fog-seen")).toHaveLength(12)
    expect(regionDescription()).toContain("6 cases visibles, 12 cases déjà vues, 0 cases jamais vues")
  })

  it("removes from the canvas and the list a pawn the new state no longer holds", () => {
    const { handlers } = mountPlayer()

    act(() => handlers.received({ event: "fog_updated", map: foggedMap(), tokens: [{ id: 901, x: 0, y: 1, label: "Ysolde" }] }))

    expect(tokenIds()).toEqual([901])
    expect(listIds()).toEqual([901])
  })

  it("adds a pawn that comes into sight", () => {
    const { handlers } = mountPlayer()
    const tokens = [
      { id: 901, x: 0, y: 1, label: "Ysolde" },
      { id: 903, x: 1, y: 2, label: "Cendrine" },
      { id: 904, x: 1, y: 0, label: "Dagmar" },
    ]

    act(() => handlers.received({ event: "fog_updated", map: foggedMap(), tokens }))

    expect(tokenIds().sort()).toEqual([901, 903, 904])
    expect(within(screen.getByRole("list", { name: labels.token_list })).getByText(/Dagmar/)).toBeTruthy()
  })

  it("keeps the user's own pawn movable although the shared state carries no mine flag", () => {
    const { handlers } = mountPlayer()

    act(() => handlers.received({ event: "fog_updated", map: foggedMap(), tokens: [{ id: 901, x: 1, y: 1, label: "Ysolde" }] }))

    const item = screen.getByRole("list", { name: labels.token_list }).querySelector('[data-token-id="901"]')
    expect(within(item).getByRole("button", { name: /Ysolde/ })).toBeTruthy()
    expect(nodes("token")[0].draggable()).toBe(true)
  })

  it("never makes another player's pawn movable from a fog_updated", () => {
    const { handlers } = mountPlayer()

    act(() => handlers.received({ event: "fog_updated", map: foggedMap(), tokens: [{ id: 903, x: 1, y: 2, label: "Cendrine" }] }))

    const item = screen.getByRole("list", { name: labels.token_list }).querySelector('[data-token-id="903"]')
    expect(within(item).queryByRole("button")).toBeNull()
  })
})

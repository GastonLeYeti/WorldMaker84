// Acceptance (Trello PWjNILfU "Île React de la carte : rendu de la grille et
// des pions (react-konva) alimenté par le canal de la partie, onglet Carte").
//
// Contract asked of the developer (the ticket leaves the names free, the tests
// need fixed ones):
// - default export of app/frontend/components/MapIsland.jsx, registered as
//   `map` in the REGISTRY of app/frontend/islands.jsx. Props: `partyId`,
//   `role` ("gm" | "player"), `labels` (texts of config/locales/fr.yml, keys
//   used here: region, token_list, token_cell, move_refused) and an optional
//   `createCable` (consumer factory, as DemoIsland; @rails/actioncable
//   createConsumer by default);
// - it subscribes to `{ channel: "PartyChannel", party_id: partyId }` and
//   draws what the channel sends (Trello lIJwq10p): `initial_state`
//   `{ event, map, tokens }` (`map: null` and no `tokens` when the map is not
//   served), `token_moved` `{ event, token_id, x, y }`, `map_updated`
//   `{ event, map }` and `map_published` `{ event, map }`. A map is
//   `{ width, height, cells, start_points? }`, cells[y][x]; a pawn
//   `{ id, x, y, label }`, plus `mine` on the player side. It never sends
//   anything on the WebSocket (no perform / send) and computes no visibility;
// - one react-konva Stage. Konva node names (attribute `name`): `grid` (one
//   node while a map is shown), `cell-<kind>` (one node per cell of kind wall,
//   city, building and terrain), `start-point` (one per start point received),
//   `token` (one per pawn, attribute `tokenId` = pawn id, holding a Text whose
//   text is the label; `draggable()` true only when the user may move it).
//   Colours of the shapes (fill, stroke) are read from the custom properties
//   of tokens.css on document.documentElement (as DemoIsland), never literal;
// - accessible alternative: a list named `labels.token_list`, one item per
//   pawn with `data-token-id`, `data-x`, `data-y` and a text holding the
//   label. A pawn the user may move holds a button whose accessible name
//   contains its label; ArrowRight / ArrowLeft / ArrowDown / ArrowUp on it
//   asks for the adjacent cell (x + 1 / x - 1 / y + 1 / y - 1). A pawn the
//   user may not move holds no button;
// - the move is `fetch("/parties/<partyId>/token_positions/<id>", { method:
//   "PATCH", headers: { "X-CSRF-Token": <meta csrf-token read at this very
//   call>, "Content-Type": "application/json" }, body: JSON {x, y} })`; the
//   token is never kept (no Web Storage, no cookie). A refusal (422 `{ errors:
//   [String] }`, or 404 without a body) shows its reason (the server's
//   message, `labels.move_refused` when there is none) in an element of role
//   "alert", and the pawn stays on (or comes back to) its cell;
// - under prefers-reduced-motion: reduce, a pawn jumps to its new cell (no
//   Konva tween).
import { act, fireEvent, render, screen, within } from "@testing-library/react"
import { readFileSync } from "node:fs"
import { join } from "node:path"
import Konva from "konva"
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest"
import MapIsland from "./MapIsland"
import { mountIslands, unmountIslands } from "../islands"

// The island mounted from the page uses the default consumer: never a real
// WebSocket in tests.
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
}

const OCCUPIED = "Cette case est déjà occupée par un autre pion."

// A 20 x 15 grid: two walls, two cities, a building, a terrain cell.
function mapOf({ withStart = true } = {}) {
  const cells = Array.from({ length: 15 }, () => Array.from({ length: 20 }, () => "empty"))
  cells[0][3] = "wall"
  cells[1][3] = "wall"
  cells[7][10] = "city"
  cells[2][15] = "city"
  cells[9][12] = "building"
  cells[5][5] = "terrain"
  const map = { width: 20, height: 15, cells }
  if (withStart) map.start_points = [[1, 1]]
  return map
}

const GM_TOKENS = [
  { id: 900001, x: 0, y: 2, label: "Aldric" },
  { id: 900002, x: 6, y: 6, label: "Brune" },
]

const TABLE_TOKENS = [
  { id: 900001, x: 0, y: 2, label: "Aldric", mine: true },
  { id: 900002, x: 6, y: 6, label: "Brune", mine: false },
]

// A cable consumer double that records the subscription and what is sent.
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

function setCsrfMeta(value) {
  document.head.querySelector('meta[name="csrf-token"]')?.remove()
  if (value === null) return
  const meta = document.createElement("meta")
  meta.setAttribute("name", "csrf-token")
  meta.setAttribute("content", value)
  document.head.appendChild(meta)
}

function stubReducedMotion(reduce) {
  window.matchMedia = vi.fn((query) => ({
    matches: reduce && query.includes("prefers-reduced-motion") && query.includes("reduce"),
    media: query,
    onchange: null,
    addListener: vi.fn(),
    removeListener: vi.fn(),
    addEventListener: vi.fn(),
    removeEventListener: vi.fn(),
    dispatchEvent: vi.fn(),
  }))
}

function jsonResponse(status, body) {
  return {
    ok: status >= 200 && status < 300,
    status,
    headers: new Headers({ "Content-Type": "application/json" }),
    json: async () => body,
    text: async () => (body === undefined ? "" : JSON.stringify(body)),
  }
}

// Mounts the island and delivers +initialState+ through the channel.
function mountIsland({ role = "gm", initialState } = {}) {
  const cable = fakeCable()
  const view = render(<MapIsland partyId={PARTY_ID} role={role} labels={labels} createCable={cable.createCable} />)
  act(() => cable.handlers.connected?.())
  if (initialState) act(() => cable.handlers.received(initialState))
  return { ...cable, ...view }
}

function mountGm() {
  return mountIsland({ role: "gm", initialState: { event: "initial_state", map: mapOf(), tokens: GM_TOKENS } })
}

function mountPlayer() {
  return mountIsland({
    role: "player",
    initialState: { event: "initial_state", map: mapOf({ withStart: false }), tokens: TABLE_TOKENS },
  })
}

function stage() {
  const stages = Konva.stages
  expect(stages.length).toBeGreaterThan(0)
  return stages[stages.length - 1]
}

const nodes = (name) => stage().find(`.${name}`)

function tokenNode(id) {
  const node = nodes("token").find((candidate) => candidate.getAttr("tokenId") === id)
  expect(node, `no Konva node named token with tokenId ${id}`).toBeTruthy()
  return node
}

function tokenTexts(node) {
  return node.find("Text").map((text) => text.text())
}

const tokenList = () => screen.getByRole("list", { name: labels.token_list })

function tokenItem(id) {
  const item = tokenList().querySelector(`[data-token-id="${id}"]`)
  expect(item, `no item with data-token-id ${id} in the list of pawns`).toBeTruthy()
  return item
}

const itemCell = (item) => [Number(item.getAttribute("data-x")), Number(item.getAttribute("data-y"))]

function moveButton(id) {
  return within(tokenItem(id)).getByRole("button", { name: new RegExp(GM_TOKENS.find((t) => t.id === id).label) })
}

// Presses an arrow key on the move control of pawn +id+ and lets fetch settle.
async function pressArrow(id, key) {
  await act(async () => {
    fireEvent.keyDown(moveButton(id), { key })
  })
}

function headerOf(init, name) {
  const headers = init?.headers
  if (!headers) return undefined
  if (headers instanceof Headers) return headers.get(name) ?? undefined
  const key = Object.keys(headers).find((candidate) => candidate.toLowerCase() === name.toLowerCase())
  return key === undefined ? undefined : headers[key]
}

let fetchMock

beforeEach(() => {
  stubReducedMotion(false)
  setCsrfMeta("csrf-token-1")
  // Accepts every move: answers the move message of the requested cell.
  fetchMock = vi.fn(async (url, init) => {
    const tokenId = Number(String(url).split("/").pop())
    return jsonResponse(200, { event: "token_moved", token_id: tokenId, ...JSON.parse(init.body) })
  })
  vi.stubGlobal("fetch", fetchMock)
  window.localStorage.clear()
  window.sessionStorage.clear()
})

afterEach(() => {
  vi.unstubAllGlobals()
  vi.restoreAllMocks()
  setCsrfMeta(null)
  document.documentElement.removeAttribute("style")
})

describe("MapIsland — mounting and channel", () => {
  it("is registered as the map island of the page", () => {
    const props = JSON.stringify({ partyId: PARTY_ID, role: "gm", labels })
    document.body.innerHTML = `<div data-island="map" data-island-props='${props}'></div>`

    act(() => mountIslands())

    expect(document.querySelectorAll('[data-island="map"] canvas').length).toBeGreaterThan(0)
    act(() => unmountIslands())
    document.body.innerHTML = ""
  })

  it("subscribes to the PartyChannel of its party and sends nothing on the WebSocket", () => {
    const { consumer, subscription } = mountGm()

    expect(consumer.subscriptions.create).toHaveBeenCalledTimes(1)
    const [identifier] = consumer.subscriptions.create.mock.calls[0]
    expect(identifier.channel).toBe("PartyChannel")
    expect(String(identifier.party_id)).toBe(String(PARTY_ID))
    expect(subscription.perform).not.toHaveBeenCalled()
    expect(subscription.send).not.toHaveBeenCalled()
    expect(consumer.send).not.toHaveBeenCalled()
  })

  it("closes its subscription or its connection when unmounted", () => {
    const { consumer, subscription, unmount } = mountGm()

    unmount()

    expect(subscription.unsubscribe.mock.calls.length + consumer.disconnect.mock.calls.length).toBeGreaterThan(0)
  })
})

describe("MapIsland — rendering of the initial state (criterion 2)", () => {
  it("draws the 20 x 15 grid with its walls, cities, building, terrain and start point", () => {
    mountGm()

    expect(nodes("grid")).toHaveLength(1)
    expect(nodes("cell-wall")).toHaveLength(2)
    expect(nodes("cell-city")).toHaveLength(2)
    expect(nodes("cell-building")).toHaveLength(1)
    expect(nodes("cell-terrain")).toHaveLength(1)
    expect(nodes("start-point")).toHaveLength(1)
  })

  it("draws the two pawns labelled with the pseudos of their owners", () => {
    mountGm()

    expect(nodes("token")).toHaveLength(2)
    expect(tokenTexts(tokenNode(900001))).toContain("Aldric")
    expect(tokenTexts(tokenNode(900002))).toContain("Brune")
  })

  it("never draws an e-mail address (labels come from the server projection only)", () => {
    const { container } = mountGm()

    const drawn = stage().find("Text").map((text) => text.text()).join(" ")
    expect(drawn).not.toMatch(/@/)
    expect(container.textContent).not.toMatch(/@/)
  })

  it("offers assistive technologies a list of the pawns with their cell", () => {
    mountGm()

    const items = within(tokenList()).getAllByRole("listitem")
    expect(items).toHaveLength(2)
    expect(tokenItem(900001).textContent).toContain("Aldric")
    expect(itemCell(tokenItem(900001))).toEqual([0, 2])
    expect(tokenItem(900002).textContent).toContain("Brune")
    expect(itemCell(tokenItem(900002))).toEqual([6, 6])
  })

  it("labels the canvas region for assistive technologies", () => {
    mountGm()

    expect(screen.getByRole("region", { name: labels.region })).toBeTruthy()
  })

  it("shows the player no map and no pawn while the map is not published", () => {
    mountIsland({ role: "player", initialState: { event: "initial_state", map: null } })

    expect(nodes("grid")).toHaveLength(0)
    expect(nodes("token")).toHaveLength(0)
    expect(document.querySelectorAll("[data-token-id]")).toHaveLength(0)
  })

  it("uses only design system tokens (tokens.css custom properties) for the colours of the shapes", () => {
    const css = readFileSync(join(process.cwd(), "app/assets/stylesheets/tokens.css"), "utf8")
    const names = [...new Set([...css.matchAll(/(--[a-z0-9-]+)\s*:/g)].map((match) => match[1]))]
    const sentinels = new Set()
    names.forEach((name, index) => {
      const value = `#${(index + 1).toString(16).padStart(6, "0")}`
      document.documentElement.style.setProperty(name, value)
      sentinels.add(value)
    })

    mountGm()

    const colours = stage()
      .find("Shape")
      .flatMap((shape) => [shape.fill(), shape.stroke()])
      .filter((colour) => typeof colour === "string" && colour !== "")
    expect(colours.length).toBeGreaterThan(0)
    expect(colours.filter((colour) => !sentinels.has(colour.trim().toLowerCase()))).toEqual([])
  })
})

describe("MapIsland — events of the channel (criteria 3 and 5)", () => {
  it("moves the pawn on token_moved, without reloading the page", () => {
    stubReducedMotion(true)
    const { handlers } = mountGm()
    const before = tokenNode(900001).getAbsolutePosition()

    act(() => handlers.received({ event: "token_moved", token_id: 900001, x: 10, y: 7 }))

    expect(itemCell(tokenItem(900001))).toEqual([10, 7])
    expect(tokenNode(900001).getAbsolutePosition()).not.toEqual(before)
    expect(itemCell(tokenItem(900002))).toEqual([6, 6])
  })

  it("ignores a token_moved about a pawn it does not know", () => {
    const { handlers } = mountGm()

    act(() => handlers.received({ event: "token_moved", token_id: 123456, x: 1, y: 1 }))

    expect(nodes("token")).toHaveLength(2)
    expect(itemCell(tokenItem(900001))).toEqual([0, 2])
  })

  it("redraws the map on map_updated and keeps the pawns", () => {
    const { handlers } = mountGm()
    const updated = mapOf()
    updated.cells[4][8] = "wall"
    updated.cells[9][12] = "empty"

    act(() => handlers.received({ event: "map_updated", map: updated }))

    expect(nodes("cell-wall")).toHaveLength(3)
    expect(nodes("cell-building")).toHaveLength(0)
    expect(nodes("token")).toHaveLength(2)
  })

  it("shows the map to the player on map_published", () => {
    const { handlers } = mountIsland({ role: "player", initialState: { event: "initial_state", map: null } })
    expect(nodes("grid")).toHaveLength(0)

    act(() => handlers.received({ event: "map_published", map: mapOf({ withStart: false }) }))

    expect(nodes("grid")).toHaveLength(1)
    expect(nodes("cell-wall")).toHaveLength(2)
    expect(nodes("cell-city")).toHaveLength(2)
  })

  it("jumps the pawn without any tween under prefers-reduced-motion", () => {
    stubReducedMotion(true)
    const to = vi.spyOn(Konva.Node.prototype, "to")
    const play = vi.spyOn(Konva.Tween.prototype, "play")
    const { handlers } = mountGm()
    const before = tokenNode(900001).getAbsolutePosition()

    act(() => handlers.received({ event: "token_moved", token_id: 900001, x: 10, y: 7 }))

    expect(tokenNode(900001).getAbsolutePosition()).not.toEqual(before)
    expect(to).not.toHaveBeenCalled()
    expect(play).not.toHaveBeenCalled()
  })
})

describe("MapIsland — move request over HTTP (criterion 4)", () => {
  it("sends the move by PATCH to the token_positions route with the CSRF token of the meta tag", async () => {
    mountGm()

    await pressArrow(900001, "ArrowRight")

    expect(fetchMock).toHaveBeenCalledTimes(1)
    const [url, init] = fetchMock.mock.calls[0]
    expect(String(url)).toMatch(new RegExp(`/parties/${PARTY_ID}/token_positions/900001$`))
    expect(init.method.toUpperCase()).toBe("PATCH")
    expect(headerOf(init, "X-CSRF-Token")).toBe("csrf-token-1")
    expect(headerOf(init, "Content-Type")).toMatch(/application\/json/)
    expect(JSON.parse(init.body)).toEqual({ x: 1, y: 2 })
  })

  it.each([
    ["ArrowLeft", { x: 5, y: 6 }],
    ["ArrowRight", { x: 7, y: 6 }],
    ["ArrowUp", { x: 6, y: 5 }],
    ["ArrowDown", { x: 6, y: 7 }],
  ])("asks with %s for the adjacent cell %o (keyboard alternative to the drag)", async (key, cell) => {
    mountGm()

    await pressArrow(900002, key)

    expect(fetchMock).toHaveBeenCalledTimes(1)
    expect(JSON.parse(fetchMock.mock.calls[0][1].body)).toEqual(cell)
  })

  it("reads the CSRF meta tag again at each call (never the value of the first call)", async () => {
    setCsrfMeta(null)
    mountGm()
    setCsrfMeta("csrf-token-1")
    await pressArrow(900002, "ArrowRight")
    setCsrfMeta("csrf-token-2")

    await pressArrow(900002, "ArrowDown")

    expect(headerOf(fetchMock.mock.calls[0][1], "X-CSRF-Token")).toBe("csrf-token-1")
    expect(headerOf(fetchMock.mock.calls[1][1], "X-CSRF-Token")).toBe("csrf-token-2")
  })

  it("never stores the CSRF token (no Web Storage, no cookie)", async () => {
    mountGm()

    await pressArrow(900001, "ArrowRight")

    const stored = [window.localStorage, window.sessionStorage].flatMap((storage) =>
      Array.from({ length: storage.length }, (_, index) => storage.getItem(storage.key(index))),
    )
    expect(stored.join(" ")).not.toContain("csrf-token-1")
    expect(document.cookie).not.toContain("csrf-token-1")
  })

  it("emits nothing on the WebSocket when moving a pawn", async () => {
    const { consumer, subscription } = mountGm()

    await pressArrow(900001, "ArrowRight")

    expect(subscription.perform).not.toHaveBeenCalled()
    expect(subscription.send).not.toHaveBeenCalled()
    expect(consumer.send).not.toHaveBeenCalled()
  })
})

describe("MapIsland — refused move (criterion 3)", () => {
  it("shows the reason given by the server and leaves the pawn on its cell", async () => {
    stubReducedMotion(true)
    fetchMock.mockImplementation(async () => jsonResponse(422, { errors: [OCCUPIED] }))
    mountGm()
    const before = tokenNode(900002).getAbsolutePosition()

    await pressArrow(900002, "ArrowRight")

    expect(screen.getByRole("alert").textContent).toContain(OCCUPIED)
    expect(itemCell(tokenItem(900002))).toEqual([6, 6])
    expect(tokenNode(900002).getAbsolutePosition()).toEqual(before)
  })

  it("shows the generic refusal when the server gives no reason (404) and leaves the pawn on its cell", async () => {
    stubReducedMotion(true)
    fetchMock.mockImplementation(async () => ({
      ok: false,
      status: 404,
      headers: new Headers({ "Content-Type": "text/html" }),
      json: async () => {
        throw new SyntaxError("not JSON")
      },
      text: async () => "<html></html>",
    }))
    mountGm()

    await pressArrow(900002, "ArrowRight")

    expect(screen.getByRole("alert").textContent).toContain(labels.move_refused)
    expect(itemCell(tokenItem(900002))).toEqual([6, 6])
  })
})

describe("MapIsland — who may move which pawn (criterion 6)", () => {
  it("lets the game master move every pawn of the table (drag and keyboard)", () => {
    mountGm()

    expect(tokenNode(900001).draggable()).toBe(true)
    expect(tokenNode(900002).draggable()).toBe(true)
    expect(within(tokenItem(900001)).queryByRole("button")).toBeTruthy()
    expect(within(tokenItem(900002)).queryByRole("button")).toBeTruthy()
  })

  it("lets a player move only the pawn marked mine", () => {
    mountPlayer()

    expect(tokenNode(900001).draggable()).toBe(true)
    expect(tokenNode(900002).draggable()).toBe(false)
    expect(within(tokenItem(900001)).queryByRole("button")).toBeTruthy()
    expect(within(tokenItem(900002)).queryByRole("button")).toBeNull()
  })

  it("emits no move request when a player tries to move a pawn that is not his", async () => {
    mountPlayer()

    await act(async () => {
      fireEvent.keyDown(tokenItem(900002), { key: "ArrowRight" })
      tokenNode(900002).fire("dragend", { evt: {} })
    })

    expect(fetchMock).not.toHaveBeenCalled()
    expect(itemCell(tokenItem(900002))).toEqual([6, 6])
  })

  it("sends the move of the player's own pawn", async () => {
    mountPlayer()

    await pressArrow(900001, "ArrowRight")

    expect(fetchMock).toHaveBeenCalledTimes(1)
    expect(String(fetchMock.mock.calls[0][0])).toMatch(/\/token_positions\/900001$/)
  })
})

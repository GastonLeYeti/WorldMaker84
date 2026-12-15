// Acceptance (game master settings of the fog), browser side: rule 4.
//
// Contract asked of the developer (the server side is in
// spec/support/fog_gm_controls_helpers.rb):
// - the initial_state of the game master carries `fog_memory` (boolean) and
//   `vision`: [{ id, name, base, skill, items, adjustment, total }];
// - when `labels.fog_controls` is given and the role is "gm", the Table panel
//   (region named `labels.hud.context_title`) holds a switch
//   (role="switch", aria-checked "true" | "false") named
//   `labels.fog_controls.memory`. A click sends
//   fetch("/parties/<partyId>/map/fog_memory", { method: "PATCH", headers:
//   { "X-CSRF-Token": <meta csrf-token>, "Content-Type": "application/json" },
//   body: JSON { fog_memory: <new value> } }); the switch shows the value the
//   server answered ({ fog_memory }); on a refusal it keeps its value and
//   `labels.fog_controls.failed` is announced (role="alert");
// - for each character of `vision`, a group (role="group") named by the
//   character name holds a description list: each <dt> is one of the texts
//   base, skill, items, adjustment and total of `labels.fog_controls`, its
//   <dd> the value (a sign is allowed: "+3", "-2" or "−2"), and two buttons
//   named `labels.fog_controls.increase` / `.decrease` with %{name} replaced.
//   A click sends fetch("/parties/<partyId>/characters/<id>/vision_adjustment",
//   { method: "PATCH", same headers, body: JSON { vision_adjustment: <adjustment ± 1> } })
//   and the group shows the entry the server answered ({ vision }). The
//   increase button is disabled at +10, the decrease one at -10;
// - a player gets neither the switch nor the steppers.
import { act, fireEvent, render, screen, within } from "@testing-library/react"
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest"
import MapIsland from "./MapIsland"

vi.mock("@rails/actioncable", () => ({
  createConsumer: () => ({ subscriptions: { create: () => ({ perform() {}, send() {}, unsubscribe() {} }) }, send() {}, disconnect() {} }),
}))

const PARTY_ID = 42

const labels = {
  region: "Carte de la partie",
  token_list: "Pions sur la carte",
  token_cell: "%{label} : colonne %{x}, ligne %{y}",
  move_refused: "Déplacement refusé.",
  publication: { action: "Publier aux joueurs", consequence: "Visible.", unpublished: "Non publiée", published: "Publiée", failed: "Échec" },
  legend: { title: "Légende", terrain: "Terrain", wall: "Mur", city: "Ville", building: "Bâtiment", start_point: "Point de départ" },
  hud: {
    context_title: "Partie",
    mode: "Mode de jeu",
    exploration: "Exploration",
    combat: "Combat",
    combat_unavailable: "Le combat n'est pas encore disponible.",
    vision: "Vision",
    vision_unavailable: "Le serveur calcule la vue des joueurs connectés. Le MJ voit toute la carte.",
    actions: "Actions",
    selection_title: "Pions",
    selection_empty: "Aucun pion sur la carte.",
    zoom: "Zoom de la carte",
    zoom_in: "Agrandir la carte",
    zoom_out: "Réduire la carte",
    zoom_level: "%{percent} %",
  },
  fog_controls: {
    memory: "Mémoire du brouillard",
    vision_title: "Rayons de vision",
    base: "Base",
    skill: "Compétence",
    items: "Objets",
    adjustment: "Ajustement du MJ",
    total: "Rayon",
    increase: "Augmenter la vision de %{name}",
    decrease: "Réduire la vision de %{name}",
    failed: "Le réglage n'a pas été enregistré. Réessayez.",
  },
}

const MAP = { width: 4, height: 3, cells: Array.from({ length: 3 }, () => Array(4).fill("empty")), start_points: [] }
const TOKENS = [
  { id: 1, x: 0, y: 0, label: "Ysolde" },
  { id: 2, x: 3, y: 2, label: "Brannoc" },
]
const VISION = [
  { id: 501, name: "Ysolde", base: 4, skill: 2, items: 0, adjustment: 3, total: 9 },
  { id: 502, name: "Brannoc", base: 4, skill: 0, items: 0, adjustment: 10, total: 14 },
  { id: 503, name: "Cendrine", base: 4, skill: 0, items: 0, adjustment: -10, total: 1 },
]

function setCsrfMeta(value) {
  document.head.querySelector('meta[name="csrf-token"]')?.remove()
  if (value === null) return
  const meta = document.createElement("meta")
  meta.setAttribute("name", "csrf-token")
  meta.setAttribute("content", value)
  document.head.appendChild(meta)
}

function jsonResponse(status, body) {
  return {
    ok: status >= 200 && status < 300,
    status,
    headers: new Headers({ "Content-Type": "application/json" }),
    json: async () => body,
    text: async () => JSON.stringify(body),
  }
}

function headerOf(init, name) {
  const headers = init?.headers
  if (!headers) return undefined
  if (headers instanceof Headers) return headers.get(name) ?? undefined
  const key = Object.keys(headers).find((candidate) => candidate.toLowerCase() === name.toLowerCase())
  return key === undefined ? undefined : headers[key]
}

function mount({ role = "gm", state = {} } = {}) {
  let handlers = {}
  const createCable = () => ({
    subscriptions: { create: (_id, callbacks) => ((handlers = callbacks), { perform() {}, send() {}, unsubscribe() {} }) },
    send() {},
    disconnect() {},
  })
  const view = render(<MapIsland partyId={PARTY_ID} role={role} labels={labels} createCable={createCable} mapPublished />)
  act(() => handlers.connected?.())
  act(() => handlers.received({ event: "initial_state", map: MAP, tokens: TOKENS, fog_memory: true, vision: VISION, ...state }))
  return view
}

const memorySwitch = () => screen.getByRole("switch", { name: labels.fog_controls.memory })
const groupOf = (name) => screen.getByRole("group", { name })
const fill = (template, name) => template.replace("%{name}", name)
const increaseOf = (name) => within(groupOf(name)).getByRole("button", { name: fill(labels.fog_controls.increase, name) })
const decreaseOf = (name) => within(groupOf(name)).getByRole("button", { name: fill(labels.fog_controls.decrease, name) })

// Value shown next to the term +term+ of the description list of +name+, as a number.
function valueOf(name, term) {
  const dt = [...groupOf(name).querySelectorAll("dt")].find((element) => element.textContent.trim() === term)
  expect(dt, `no « ${term} » term for ${name}`).toBeTruthy()
  const dd = dt.nextElementSibling
  expect(dd?.tagName).toBe("DD")
  return Number(dd.textContent.trim().replace("−", "-").replace("+", ""))
}

async function click(element) {
  await act(async () => {
    fireEvent.click(element)
  })
}

let fetchMock

beforeEach(() => {
  setCsrfMeta("csrf-token-1")
  fetchMock = vi.fn(async (url, init) => {
    const body = JSON.parse(init.body)
    if (String(url).endsWith("/map/fog_memory")) return jsonResponse(200, { fog_memory: body.fog_memory })
    const id = Number(String(url).split("/").at(-2))
    const entry = VISION.find((candidate) => candidate.id === id)
    const total = Math.max(1, entry.base + entry.skill + entry.items + body.vision_adjustment)
    return jsonResponse(200, { vision: { ...entry, adjustment: body.vision_adjustment, total } })
  })
  vi.stubGlobal("fetch", fetchMock)
})

afterEach(() => {
  vi.unstubAllGlobals()
  vi.restoreAllMocks()
  setCsrfMeta(null)
})

describe("MapIsland — memory of the fog (game master)", () => {
  it("shows a switch « Mémoire du brouillard » in the Table panel, on by default", () => {
    mount()
    const panel = screen.getByRole("region", { name: labels.hud.context_title })

    const toggle = within(panel).getByRole("switch", { name: labels.fog_controls.memory })
    expect(toggle.getAttribute("aria-checked")).toBe("true")
  })

  it("shows the switch off when the server says the memory is off", () => {
    mount({ state: { fog_memory: false } })

    expect(memorySwitch().getAttribute("aria-checked")).toBe("false")
  })

  it("sends PATCH /parties/<id>/map/fog_memory with the CSRF token of the meta tag and fog_memory false", async () => {
    mount()
    setCsrfMeta("csrf-token-at-click")
    await click(memorySwitch())

    expect(fetchMock).toHaveBeenCalledTimes(1)
    const [url, init] = fetchMock.mock.calls[0]
    expect(String(url)).toBe(`/parties/${PARTY_ID}/map/fog_memory`)
    expect(init.method).toBe("PATCH")
    expect(headerOf(init, "X-CSRF-Token")).toBe("csrf-token-at-click")
    expect(headerOf(init, "Content-Type")).toMatch(/application\/json/)
    expect(JSON.parse(init.body)).toEqual({ fog_memory: false })
  })

  it("shows the value answered by the server once accepted", async () => {
    mount()
    await click(memorySwitch())

    expect(memorySwitch().getAttribute("aria-checked")).toBe("false")
  })

  it("keeps its value and announces the failure when the server refuses", async () => {
    fetchMock.mockImplementation(async () => jsonResponse(422, { errors: ["Invalide"] }))
    mount()
    await click(memorySwitch())

    expect(memorySwitch().getAttribute("aria-checked")).toBe("true")
    expect(screen.getByRole("alert").textContent).toContain(labels.fog_controls.failed)
  })
})

describe("MapIsland — adjustment of the vision radius (game master)", () => {
  it("shows for each character its radius broken down: base, skill, items, adjustment and total", () => {
    mount()

    expect(valueOf("Ysolde", labels.fog_controls.base)).toBe(4)
    expect(valueOf("Ysolde", labels.fog_controls.skill)).toBe(2)
    expect(valueOf("Ysolde", labels.fog_controls.items)).toBe(0)
    expect(valueOf("Ysolde", labels.fog_controls.adjustment)).toBe(3)
    expect(valueOf("Ysolde", labels.fog_controls.total)).toBe(9)
    expect(valueOf("Cendrine", labels.fog_controls.adjustment)).toBe(-10)
    expect(valueOf("Cendrine", labels.fog_controls.total)).toBe(1)
  })

  it("sends PATCH .../characters/<id>/vision_adjustment with the adjustment plus one on increase", async () => {
    mount()
    await click(increaseOf("Ysolde"))

    expect(fetchMock).toHaveBeenCalledTimes(1)
    const [url, init] = fetchMock.mock.calls[0]
    expect(String(url)).toBe(`/parties/${PARTY_ID}/characters/501/vision_adjustment`)
    expect(init.method).toBe("PATCH")
    expect(headerOf(init, "X-CSRF-Token")).toBe("csrf-token-1")
    expect(JSON.parse(init.body)).toEqual({ vision_adjustment: 4 })
  })

  it("sends the adjustment minus one on decrease", async () => {
    mount()
    await click(decreaseOf("Ysolde"))

    expect(JSON.parse(fetchMock.mock.calls[0][1].body)).toEqual({ vision_adjustment: 2 })
  })

  it("shows the breakdown answered by the server once accepted", async () => {
    mount()
    await click(increaseOf("Ysolde"))

    expect(valueOf("Ysolde", labels.fog_controls.adjustment)).toBe(4)
    expect(valueOf("Ysolde", labels.fog_controls.total)).toBe(10)
  })

  it("keeps the breakdown and announces the failure when the server refuses", async () => {
    fetchMock.mockImplementation(async () => jsonResponse(422, { errors: ["Invalide"] }))
    mount()
    await click(increaseOf("Ysolde"))

    expect(valueOf("Ysolde", labels.fog_controls.adjustment)).toBe(3)
    expect(screen.getByRole("alert").textContent).toContain(labels.fog_controls.failed)
  })

  it("disables the increase at +10 and the decrease at -10", () => {
    mount()

    expect(increaseOf("Brannoc").disabled).toBe(true)
    expect(decreaseOf("Brannoc").disabled).toBe(false)
    expect(decreaseOf("Cendrine").disabled).toBe(true)
    expect(increaseOf("Cendrine").disabled).toBe(false)
  })
})

describe("MapIsland — a player gets no fog controls", () => {
  it("shows neither the switch nor the steppers, even when a message carried the fields", () => {
    mount({ role: "player" })

    expect(screen.queryByRole("switch", { name: labels.fog_controls.memory })).toBeNull()
    expect(screen.queryByRole("button", { name: fill(labels.fog_controls.increase, "Ysolde") })).toBeNull()
    expect(screen.queryByRole("button", { name: fill(labels.fog_controls.decrease, "Ysolde") })).toBeNull()
  })
})

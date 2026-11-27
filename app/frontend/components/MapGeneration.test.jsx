// Acceptance (Trello TsIH1iDQ "Écran MJ : carte « générer ou grille vide »
// (réglages, aperçu du tirage, autre tirage, utiliser et retoucher, carte
// vierge)"), island side. The page side (props and labels handed by the
// server, server refusals) is spec/requests/map_tab/map_generation_screen_spec.rb.
//
// Contract asked of the developer, on top of the one of the map island
// (MapIsland.test.jsx, Trello PWjNILfU: props `partyId`, `role`, `labels`,
// `createCable`; map read from the PartyChannel initial state) and of the
// publish button (MapPublication.test.jsx, Trello YcQr9wZu: `mapPublished`).
// The ticket leaves the names free, the tests need fixed ones:
// - the screen is shown by MapIsland itself, for role "gm" only, when the
//   PartyChannel initial state says `map: null`. A player never gets it, even
//   when the page forges the generation labels; a game master whose party has
//   a map never gets it either;
// - texts under `labels.generation` (config/locales/fr.yml, see LABELS below
//   for the keys); the ambiances are `labels.generation.ambiances`, keyed by
//   the MapGen::Generator::AMBIANCES keys, shown in that order;
// - two <section> elements named by their title (role "region"):
//   labels.generation.generate_title ("Générer une carte") and
//   labels.generation.blank_title ("Carte vierge");
// - each section has its own design system Segmented (role "group", class
//   `ds-segmented`, named labels.generation.size) whose segments are real
//   <button aria-pressed>: "30 × 20", "40 × 30", "60 × 40" and
//   labels.generation.custom_size ("Personnalisée"). The custom segment shows,
//   in that section, two fields labelled labels.generation.width and
//   labels.generation.height. The island never clamps nor refuses a size: the
//   server owns the 1..100 bound;
// - generate section: a Segmented named labels.generation.ambiance (one
//   segment or chip <button aria-pressed> per ambiance), a Segmented whose
//   name starts with labels.generation.cities with segments "0", "1", "2", and
//   a range input (role "slider") labelled labels.generation.density, 0..100;
// - buttons (real <button>, class `ds-button`): labels.generation.reroll
//   ("Autre tirage") and labels.generation.use ("Utiliser et retoucher") in
//   the generate section, labels.generation.open_editor ("Ouvrir l'éditeur")
//   in the blank section;
// - "Autre tirage" sends `fetch("/parties/<id>/map_preview", { method: "POST",
//   headers: { "X-CSRF-Token": <meta csrf-token>, "Content-Type":
//   "application/json", Accept: "application/json" }, body: JSON })` with
//   `width`, `height`, `ambiance`, `cities`, `density` and no `seed` (the
//   server draws it). The answer `{ seed, width, height, cells }` is drawn with
//   the island's grid component (react-konva, Konva node names `grid` and
//   `cell-<kind>` as in MapIsland.test.jsx) and its seed is written as
//   labels.generation.seed ("Tirage %{seed}"). The island may also ask for a
//   preview on its own (at mount): never for a save;
// - "Utiliser et retoucher" sends `POST /parties/<id>/map` with `mode:
//   "generated"`, the settings and the `seed` of the preview on screen;
//   "Ouvrir l'éditeur" sends `mode: "empty"` with `width` and `height` of the
//   blank section. On a 2xx answer `{ width, height, cells, start_points }`
//   the screen leaves the "no map" state and the island draws that map;
// - on a 422, each message of `field_errors[<field>]` is written next to that
//   field: in an element referenced by `aria-describedby` (or
//   `aria-errormessage`) of the field, of its Segmented group or of one of its
//   segments; a text field also gets `aria-invalid="true"`. A refused preview
//   leaves no draw shown as valid (no "Tirage <seed>" of a former draw, no
//   save from "Utiliser et retoucher"). A message of `errors` without field
//   (409 "already exists") is written in a role="alert" element.
import { act, fireEvent, render, screen, waitFor, within } from "@testing-library/react"
import Konva from "konva"
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest"
import MapIsland from "./MapIsland"

const PARTY_ID = 42
const PREVIEW_URL = `/parties/${PARTY_ID}/map_preview`
const MAP_URL = `/parties/${PARTY_ID}/map`

const GENERATION = {
  heading: "Cette table n’a pas encore de carte",
  intro:
    "Générez-en une à partir de quelques réglages, ou partez d’une grille vide. Dans les deux cas vous la retouchez dans l’éditeur avant de la publier aux joueurs.",
  generate_title: "Générer une carte",
  size: "Dimensions de la grille",
  custom_size: "Personnalisée",
  width: "Largeur",
  height: "Hauteur",
  ambiance: "Ambiance",
  ambiances: { forest: "Forêt", underground: "Souterrain", coast: "Côte", city: "Cité", ruins: "Ruines" },
  cities: "Nombre de villes",
  cities_hint: "deux au maximum",
  density: "Densité d’obstacles",
  notice: "La génération ne touche ni aux PNJ ni à la bible déjà produits.",
  preview: "Aperçu du tirage",
  seed: "Tirage %{seed}",
  reroll: "Autre tirage",
  use: "Utiliser et retoucher",
  blank_title: "Carte vierge",
  blank_intro:
    "Une grille vide aux dimensions choisies. Vous dessinez terrain, murs, villes et point de départ vous-même dans l’éditeur.",
  open_editor: "Ouvrir l’éditeur",
}

const LABELS = {
  region: "Carte de la partie",
  token_list: "Pions sur la carte",
  token_cell: "%{label} : colonne %{x}, ligne %{y}",
  move_refused: "Déplacement refusé.",
  empty: "Aucune carte n'est affichée pour le moment.",
  generation: GENERATION,
}

const PRESETS = [
  [30, 20],
  [40, 30],
  [60, 40],
]

const MESSAGES = {
  width: "La largeur doit être un nombre entier de 1 à 100 cases.",
  height: "La hauteur doit être un nombre entier de 1 à 100 cases.",
  cities: "Le nombre de villes doit être un nombre entier de 0 à 2.",
  density: "La densité d'obstacles doit être un nombre entier de 0 à 100.",
  already_exists: "Cette partie a déjà sa carte principale : elle n'est pas remplacée.",
}

const escapeRegExp = (text) => text.replace(/[.*+?^${}()|[\]\\]/g, "\\$&")
const seedText = (seed) => GENERATION.seed.replace("%{seed}", String(seed))
const presetName = (width, height) => new RegExp(`^\\s*${width}\\s*×\\s*${height}\\s*$`)

// Rows of +height+ x +width+ empty cells, with a wall in two opposite corners
// (lets a test read the drawn dimensions from the Konva nodes).
function cornerWalls(width, height, extraWalls = 0) {
  const cells = Array.from({ length: height }, () => Array.from({ length: width }, () => "empty"))
  cells[0][0] = "wall"
  cells[height - 1][width - 1] = "wall"
  for (let index = 1; index <= extraWalls && index < width - 1; index += 1) cells[0][index] = "wall"
  return cells
}

function emptyCells(width, height) {
  return Array.from({ length: height }, () => Array.from({ length: width }, () => "empty"))
}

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

// Server double. Previews answer seeds 1111, 2222, 3333... (one per call) with
// the requested dimensions and 1 + n walls; +refusePreview+ / +refuseSave+
// return a 422 body (or null to accept) for a request body.
function fakeServer({ refusePreview = () => null, refuseSave = () => null, saveStatus = 201, saveBody = null } = {}) {
  const state = { previews: [], saves: [] }
  const fetchMock = vi.fn(async (url, options = {}) => {
    const body = JSON.parse(options.body || "{}")
    if (String(url) === PREVIEW_URL) {
      const refusal = refusePreview(body)
      if (refusal) return jsonResponse(422, refusal)
      const width = Number(body.width)
      const height = Number(body.height)
      const seed = 1111 * (state.previews.length + 1)
      const answer = { seed, width, height, cells: cornerWalls(width, height, state.previews.length) }
      state.previews.push({ body, answer })
      return jsonResponse(200, answer)
    }
    if (String(url) === MAP_URL) {
      const refusal = refuseSave(body)
      if (refusal) return jsonResponse(422, refusal)
      state.saves.push(body)
      if (saveStatus >= 300) return jsonResponse(saveStatus, saveBody)
      const width = Number(body.width)
      const height = Number(body.height)
      const cells = body.mode === "empty" ? emptyCells(width, height) : cornerWalls(width, height)
      return jsonResponse(saveStatus, saveBody || { width, height, cells, start_points: [[1, 1]] })
    }
    return jsonResponse(404, {})
  })
  global.fetch = fetchMock
  return { state, fetchMock, lastPreview: () => state.previews[state.previews.length - 1] }
}

const callsTo = (url) => fetch.mock.calls.filter(([called]) => String(called) === url)

// Mounts the island and delivers the PartyChannel initial state.
function mountIsland({ role = "gm", map = null, tokens = [], labels = LABELS, props = {} } = {}) {
  const cable = fakeCable()
  const view = render(
    <MapIsland partyId={PARTY_ID} role={role} labels={labels} createCable={cable.createCable} {...props} />,
  )
  act(() => cable.handlers.connected?.())
  act(() => cable.handlers.received(map ? { event: "initial_state", map, tokens } : { event: "initial_state", map: null }))
  return { ...cable, ...view }
}

const mountGmWithoutMap = () => mountIsland({ role: "gm", map: null, props: { mapPublished: false } })

const generateSection = () => screen.queryByRole("region", { name: GENERATION.generate_title })
const blankSection = () => screen.queryByRole("region", { name: GENERATION.blank_title })

function requireSection(section, name) {
  expect(section, `no section named « ${name} »`).toBeTruthy()
  return section
}

const requireGenerate = () => requireSection(generateSection(), GENERATION.generate_title)
const requireBlank = () => requireSection(blankSection(), GENERATION.blank_title)

const sizeGroup = (section) => within(section).getByRole("group", { name: GENERATION.size })
const citiesGroup = () =>
  within(requireGenerate()).getByRole("group", { name: new RegExp(`^${escapeRegExp(GENERATION.cities)}`) })
const ambianceGroup = () => within(requireGenerate()).getByRole("group", { name: GENERATION.ambiance })
const densitySlider = () => within(requireGenerate()).getByRole("slider", { name: GENERATION.density })
const button = (section, name) => within(section).getByRole("button", { name })

async function click(element) {
  await act(async () => {
    fireEvent.click(element)
  })
}

async function pickPreset(section, width, height) {
  await click(within(sizeGroup(section)).getByRole("button", { name: presetName(width, height) }))
}

async function pickCustom(section, width, height) {
  await click(within(sizeGroup(section)).getByRole("button", { name: GENERATION.custom_size }))
  fireEvent.change(within(section).getByLabelText(GENERATION.width), { target: { value: String(width) } })
  fireEvent.change(within(section).getByLabelText(GENERATION.height), { target: { value: String(height) } })
}

// Sets every generation setting explicitly (no default of the plank is relied on).
async function setGenerationSettings({ width = 40, height = 30, custom = false, ambiance = "Souterrain", cities = "2", density = 55 } = {}) {
  const section = requireGenerate()
  if (custom) await pickCustom(section, width, height)
  else await pickPreset(section, width, height)
  await click(within(ambianceGroup()).getByRole("button", { name: ambiance }))
  await click(within(citiesGroup()).getByRole("button", { name: cities }))
  fireEvent.change(densitySlider(), { target: { value: String(density) } })
}

async function reroll() {
  await click(button(requireGenerate(), GENERATION.reroll))
}

// Konva stages currently drawing a grid (the 1-pixel stage of "no map" draws none).
const gridStages = () => Konva.stages.filter((stage) => stage.find(".grid").length > 0)

function singleGridStage() {
  const stages = gridStages()
  expect(stages, "expected exactly one drawn grid").toHaveLength(1)
  return stages[0]
}

// Dimensions read from the wall drawn in the bottom-right corner of the grid.
function drawnDimensions(stage) {
  const walls = stage.find(".cell-wall")
  const last = walls.reduce((far, wall) => (wall.x() + wall.y() > far.x() + far.y() ? wall : far), walls[0])
  return { width: Math.round(last.x() / last.width()) + 1, height: Math.round(last.y() / last.height()) + 1 }
}

// Text of the elements referenced by aria-describedby / aria-errormessage of +elements+.
function describedText(...elements) {
  return elements
    .flatMap((element) => [element.getAttribute("aria-describedby"), element.getAttribute("aria-errormessage")])
    .filter(Boolean)
    .flatMap((ids) => ids.split(/\s+/))
    .map((id) => document.getElementById(id)?.textContent || "")
    .join(" ")
}

function groupDescription(group) {
  return describedText(group, ...within(group).queryAllByRole("button"))
}

const has = (text) => screen.queryByText(text, { exact: false }) !== null

beforeEach(() => {
  setCsrfMeta("csrf-token-1")
  fakeServer()
})

afterEach(() => {
  vi.restoreAllMocks()
  delete global.fetch
})

describe("criterion 1: Étant donné un joueur, un étranger ou un anonyme / Quand il ouvre l'onglet Carte d'une table sans carte / Alors il ne voit ni les réglages de génération ni les actions MJ", () => {
  it("shows a player of the table neither the generation settings nor the game master actions", () => {
    mountIsland({ role: "player", map: null, labels: { ...LABELS, generation: undefined } })

    expect(generateSection()).toBeNull()
    expect(blankSection()).toBeNull()
    expect(screen.queryByRole("button", { name: GENERATION.reroll })).toBeNull()
    expect(screen.queryByRole("button", { name: GENERATION.use })).toBeNull()
    expect(screen.queryByRole("button", { name: GENERATION.open_editor })).toBeNull()
  })

  it("shows a player no generation screen even when the page forges the generation labels", () => {
    mountIsland({ role: "player", map: null })

    expect(generateSection()).toBeNull()
    expect(blankSection()).toBeNull()
    expect(has(GENERATION.heading)).toBe(false)
    expect(screen.queryByRole("button", { name: GENERATION.reroll })).toBeNull()
  })

  it("never asks the server for a preview or a save from a player's island", async () => {
    mountIsland({ role: "player", map: null })
    await act(async () => {})

    expect(callsTo(PREVIEW_URL)).toHaveLength(0)
    expect(callsTo(MAP_URL)).toHaveLength(0)
  })

  it("does not show the generation screen to the game master of a party that already has its map", () => {
    mountIsland({ role: "gm", map: { width: 20, height: 15, cells: cornerWalls(20, 15) }, props: { mapPublished: false } })

    expect(generateSection()).toBeNull()
    expect(blankSection()).toBeNull()
  })

  it("shows the game master of a table without map the generation screen", () => {
    mountGmWithoutMap()

    expect(requireGenerate()).toBeTruthy()
    expect(requireBlank()).toBeTruthy()
    expect(screen.getByText(GENERATION.heading)).toBeTruthy()
  })
})

describe("criterion 2: Étant donné le MJ d'une table sans carte / Quand il règle une densité ou un nombre de villes hors bornes (réponse 422 du serveur) / Alors le message de `field_errors` de la clé du champ (`density` ou `cities`) est écrit en clair près de ce champ, et aucun aperçu ni carte n'est affiché comme valide", () => {
  it("writes the density message of field_errors next to the density slider", async () => {
    fakeServer({ refusePreview: () => ({ errors: [MESSAGES.density], field_errors: { density: [MESSAGES.density] } }) })
    mountGmWithoutMap()
    await setGenerationSettings({ density: 70 })
    await reroll()

    await waitFor(() => expect(describedText(densitySlider())).toContain(MESSAGES.density))
  })

  it("writes the cities message of field_errors next to the cities control", async () => {
    fakeServer({ refusePreview: () => ({ errors: [MESSAGES.cities], field_errors: { cities: [MESSAGES.cities] } }) })
    mountGmWithoutMap()
    await setGenerationSettings({ cities: "2" })
    await reroll()

    await waitFor(() => expect(groupDescription(citiesGroup())).toContain(MESSAGES.cities))
  })

  it("does not write the density message next to the cities control (the key of the field decides)", async () => {
    fakeServer({ refusePreview: () => ({ errors: [MESSAGES.density], field_errors: { density: [MESSAGES.density] } }) })
    mountGmWithoutMap()
    await setGenerationSettings()
    await reroll()

    await waitFor(() => expect(describedText(densitySlider())).toContain(MESSAGES.density))
    expect(groupDescription(citiesGroup())).not.toContain(MESSAGES.density)
  })

  it("leaves no former draw shown as valid after a refused preview, and saves nothing from it", async () => {
    let refuse = false
    const server = fakeServer({
      refusePreview: () => (refuse ? { errors: [MESSAGES.density], field_errors: { density: [MESSAGES.density] } } : null),
    })
    mountGmWithoutMap()
    await setGenerationSettings()
    await reroll()
    const former = server.lastPreview().answer.seed
    await waitFor(() => expect(has(seedText(former))).toBe(true))

    refuse = true
    fireEvent.change(densitySlider(), { target: { value: "70" } })
    await reroll()
    await waitFor(() => expect(describedText(densitySlider())).toContain(MESSAGES.density))

    expect(has(seedText(former))).toBe(false)
    const use = button(requireGenerate(), GENERATION.use)
    if (!use.disabled) await click(use)
    expect(callsTo(MAP_URL)).toHaveLength(0)
  })
})

describe("criterion 3: Étant donné le MJ qui clique sur « Autre tirage » / Quand le nouveau tirage s'affiche / Alors l'aperçu change (nouvelle graine), rien n'est enregistré tant qu'il n'a pas cliqué sur « Utiliser et retoucher » (ou sur le bouton d'enregistrement de la carte vierge)", () => {
  it("POSTs the settings to the preview action with the CSRF token, as JSON, without seed", async () => {
    mountGmWithoutMap()
    await setGenerationSettings({ width: 60, height: 40, ambiance: "Ruines", cities: "1", density: 70 })
    setCsrfMeta("csrf-token-at-click")
    await reroll()

    const calls = callsTo(PREVIEW_URL)
    expect(calls.length).toBeGreaterThan(0)
    const [, options] = calls[calls.length - 1]
    expect(options.method).toBe("POST")
    const headers = new Headers(options.headers)
    expect(headers.get("X-CSRF-Token")).toBe("csrf-token-at-click")
    expect(headers.get("Content-Type")).toMatch(/application\/json/)
    const body = JSON.parse(options.body)
    expect({
      width: String(body.width),
      height: String(body.height),
      ambiance: body.ambiance,
      cities: String(body.cities),
      density: String(body.density),
    }).toEqual({ width: "60", height: "40", ambiance: "ruins", cities: "1", density: "70" })
    expect(body.seed ?? null).toBeNull()
  })

  it("draws the preview with the grid component and writes its seed (« Tirage <seed> »)", async () => {
    const server = fakeServer()
    mountGmWithoutMap()
    await setGenerationSettings({ width: 30, height: 20 })
    await reroll()

    const { answer } = server.lastPreview()
    await waitFor(() => expect(has(seedText(answer.seed))).toBe(true))
    const stage = singleGridStage()
    expect(stage.find(".cell-wall")).toHaveLength(answer.cells.flat().filter((cell) => cell === "wall").length)
    expect(drawnDimensions(stage)).toEqual({ width: 30, height: 20 })
  })

  it("changes the preview on « Autre tirage »: new seed, new cells", async () => {
    const server = fakeServer()
    mountGmWithoutMap()
    await setGenerationSettings()
    await reroll()
    const first = server.lastPreview().answer
    await waitFor(() => expect(has(seedText(first.seed))).toBe(true))
    const firstWalls = singleGridStage().find(".cell-wall").length

    await reroll()
    const second = server.lastPreview().answer
    expect(second.seed).not.toBe(first.seed)
    await waitFor(() => expect(has(seedText(second.seed))).toBe(true))
    expect(has(seedText(first.seed))).toBe(false)
    expect(singleGridStage().find(".cell-wall").length).not.toBe(firstWalls)
  })

  it("saves nothing while the game master only re-rolls", async () => {
    mountGmWithoutMap()
    await setGenerationSettings()
    await reroll()
    await reroll()
    await reroll()

    expect(callsTo(MAP_URL)).toHaveLength(0)
    expect(requireGenerate()).toBeTruthy()
  })

  it("saves the draw on screen (mode generated, same settings, seed of the preview shown) on « Utiliser et retoucher »", async () => {
    const server = fakeServer()
    mountGmWithoutMap()
    await setGenerationSettings({ width: 40, height: 30, ambiance: "Forêt", cities: "2", density: 30 })
    await reroll()
    await reroll()
    const shown = server.lastPreview().answer.seed
    await waitFor(() => expect(has(seedText(shown))).toBe(true))
    setCsrfMeta("csrf-token-at-save")

    await click(button(requireGenerate(), GENERATION.use))

    const calls = callsTo(MAP_URL)
    expect(calls).toHaveLength(1)
    const [, options] = calls[0]
    expect(options.method).toBe("POST")
    expect(new Headers(options.headers).get("X-CSRF-Token")).toBe("csrf-token-at-save")
    const body = JSON.parse(options.body)
    expect({
      mode: body.mode,
      seed: String(body.seed),
      width: String(body.width),
      height: String(body.height),
      ambiance: body.ambiance,
      cities: String(body.cities),
      density: String(body.density),
    }).toEqual({ mode: "generated", seed: String(shown), width: "40", height: "30", ambiance: "forest", cities: "2", density: "30" })
  })
})

describe("criterion 4: Étant donné le MJ qui retient un tirage (« Utiliser et retoucher ») ou la carte vierge (« Ouvrir l'éditeur ») / Quand l'enregistrement réussit / Alors l'écran quitte l'état « sans carte » et la carte enregistrée s'affiche dans l'onglet Carte avec les mêmes dimensions", () => {
  it("leaves the « no map » state and draws the saved draw with its dimensions", async () => {
    mountGmWithoutMap()
    await setGenerationSettings({ width: 30, height: 20 })
    await reroll()
    await waitFor(() => expect(gridStages()).toHaveLength(1))

    await click(button(requireGenerate(), GENERATION.use))

    await waitFor(() => expect(generateSection()).toBeNull())
    expect(blankSection()).toBeNull()
    expect(has(GENERATION.heading)).toBe(false)
    expect(drawnDimensions(singleGridStage())).toEqual({ width: 30, height: 20 })
  })

  it("saves the blank grid (mode empty, dimensions of the blank section) on « Ouvrir l'éditeur »", async () => {
    mountGmWithoutMap()
    const section = requireBlank()
    await pickPreset(section, 60, 40)

    await click(button(section, GENERATION.open_editor))

    const calls = callsTo(MAP_URL)
    expect(calls).toHaveLength(1)
    const body = JSON.parse(calls[0][1].body)
    expect({ mode: body.mode, width: String(body.width), height: String(body.height) }).toEqual({
      mode: "empty",
      width: "60",
      height: "40",
    })
    expect(new Headers(calls[0][1].headers).get("X-CSRF-Token")).toBe("csrf-token-1")
  })

  it("leaves the « no map » state and draws the saved blank grid with its dimensions", async () => {
    mountGmWithoutMap()
    const section = requireBlank()
    await pickPreset(section, 40, 30)

    await click(button(section, GENERATION.open_editor))

    await waitFor(() => expect(blankSection()).toBeNull())
    expect(generateSection()).toBeNull()
    const stage = singleGridStage()
    expect(stage.find(".cell-wall")).toHaveLength(0)
    expect(stage.width() / stage.height()).toBeCloseTo(40 / 30, 5)
  })

  it("keeps the screen and writes the server message in an alert when the save is refused without field (409)", async () => {
    fakeServer({ saveStatus: 409, saveBody: { errors: [MESSAGES.already_exists] } })
    mountGmWithoutMap()
    const section = requireBlank()
    await pickPreset(section, 30, 20)

    await click(button(section, GENERATION.open_editor))

    await waitFor(() => expect(screen.getByRole("alert").textContent).toContain(MESSAGES.already_exists))
    expect(blankSection()).toBeTruthy()
  })
})

describe("criterion 5: Étant donné l'écran livré / Quand on le compare à la planche, au design system et aux règles d'accessibilité / Alors blocs, hiérarchie et libellés sont conformes, éléments interactifs réels, nom accessible", () => {
  it("shows the blocks of the plank with its labels (heading, intro, both sections, preview, notice)", () => {
    mountGmWithoutMap()

    expect(screen.getByRole("heading", { name: GENERATION.heading })).toBeTruthy()
    for (const text of [GENERATION.intro, GENERATION.notice, GENERATION.preview, GENERATION.blank_intro]) {
      expect(has(text), `missing « ${text} »`).toBe(true)
    }
    expect(requireGenerate()).toBeTruthy()
    expect(requireBlank()).toBeTruthy()
  })

  it("offers the three preset sizes and « Personnalisée » in each section, as design system segments", () => {
    mountGmWithoutMap()

    for (const section of [requireGenerate(), requireBlank()]) {
      const group = sizeGroup(section)
      expect(group.classList.contains("ds-segmented")).toBe(true)
      for (const [width, height] of PRESETS) {
        const segment = within(group).getByRole("button", { name: presetName(width, height) })
        expect(segment.tagName).toBe("BUTTON")
        expect(segment.hasAttribute("aria-pressed")).toBe(true)
      }
      expect(within(group).getByRole("button", { name: GENERATION.custom_size }).hasAttribute("aria-pressed")).toBe(true)
    }
  })

  it("marks the picked size as pressed, and only it", async () => {
    mountGmWithoutMap()
    const group = sizeGroup(requireGenerate())

    await pickPreset(requireGenerate(), 60, 40)

    expect(within(group).getByRole("button", { name: presetName(60, 40) }).getAttribute("aria-pressed")).toBe("true")
    expect(within(group).getByRole("button", { name: presetName(30, 20) }).getAttribute("aria-pressed")).toBe("false")
  })

  it("offers every ambiance of the labels in their order, cities 0 to 2 and a 0-100 density slider", () => {
    mountGmWithoutMap()

    const ambiances = within(ambianceGroup()).getAllByRole("button").map((element) => element.textContent.trim())
    expect(ambiances).toEqual(Object.values(GENERATION.ambiances))
    const cities = within(citiesGroup()).getAllByRole("button").map((element) => element.textContent.trim())
    expect(cities).toEqual(["0", "1", "2"])
    expect(densitySlider().getAttribute("min")).toBe("0")
    expect(densitySlider().getAttribute("max")).toBe("100")
  })

  it("uses real design system buttons for « Autre tirage », « Utiliser et retoucher » and « Ouvrir l'éditeur »", () => {
    mountGmWithoutMap()

    for (const element of [
      button(requireGenerate(), GENERATION.reroll),
      button(requireGenerate(), GENERATION.use),
      button(requireBlank(), GENERATION.open_editor),
    ]) {
      expect(element.tagName).toBe("BUTTON")
      expect(element.classList.contains("ds-button")).toBe(true)
    }
  })

  // The only exception (Trello FzNpkiXM, Segmented.test.jsx): the measured
  // geometry of the sliding pill, set through the CSSOM as the custom
  // properties --segmented-x / --segmented-width of a .ds-segmented group.
  // CSSOM writes are allowed by the CSP and carry no colour nor duration.
  const onlyPillGeometry = (element) =>
    element.classList.contains("ds-segmented") &&
    Array.from({ length: element.style.length }, (_, index) => element.style.item(index)).every((name) => name === "--segmented-x" || name === "--segmented-width")

  it("writes no inline style on the generation screen (styles come from the design system tokens)", () => {
    mountGmWithoutMap()

    for (const section of [requireGenerate(), requireBlank()]) {
      const styled = [section, ...section.querySelectorAll("*")].filter(
        (element) =>
          element.hasAttribute("style") &&
          !onlyPillGeometry(element) &&
          !element.closest(".konvajs-content") &&
          !element.querySelector(":scope > .konvajs-content"),
      )
      expect(styled.map((element) => element.outerHTML.slice(0, 80))).toEqual([])
    }
  })

  it("gives every Segmented of the screen its single decorative sliding pill (Trello FzNpkiXM)", () => {
    mountGmWithoutMap()

    const groups = [requireGenerate(), requireBlank()].flatMap((section) => [...section.querySelectorAll(".ds-segmented")])
    expect(groups.length).toBeGreaterThanOrEqual(4)
    for (const group of groups) {
      const indicators = group.querySelectorAll(".ds-segmented__indicator")
      expect(indicators.length).toBe(1)
      expect(indicators[0].getAttribute("aria-hidden")).toBe("true")
      expect(indicators[0].textContent).toBe("")
    }
  })

  it("gives every button of the screen an accessible name", () => {
    mountGmWithoutMap()

    for (const section of [requireGenerate(), requireBlank()]) {
      for (const element of within(section).getAllByRole("button")) {
        const name = (element.getAttribute("aria-label") || element.textContent || "").trim()
        expect(name, element.outerHTML.slice(0, 80)).not.toBe("")
      }
    }
  })
})

describe("criterion 6: Étant donné le MJ qui choisit la taille « personnalisée » et saisit une largeur ou une hauteur hors de 1..100 / Quand il demande un aperçu ou un enregistrement / Alors le serveur refuse, le message de `field_errors` (`width` ou `height`) est écrit près du champ, aucune carte n'est écrite ; 1 et 100 sont acceptés et chaque taille prédéfinie produit un aperçu de ces dimensions", () => {
  const refuseOutOfBounds = (body) => {
    const field_errors = {}
    if (Number(body.width) < 1 || Number(body.width) > 100) field_errors.width = [MESSAGES.width]
    if (Number(body.height) < 1 || Number(body.height) > 100) field_errors.height = [MESSAGES.height]
    return Object.keys(field_errors).length ? { errors: Object.values(field_errors).flat(), field_errors } : null
  }

  it("sends a custom width of 101 to the server as typed (the island does not clamp it)", async () => {
    fakeServer({ refusePreview: refuseOutOfBounds })
    mountGmWithoutMap()
    await setGenerationSettings({ custom: true, width: 101, height: 30 })
    await reroll()

    const calls = callsTo(PREVIEW_URL)
    const body = JSON.parse(calls[calls.length - 1][1].body)
    expect(String(body.width)).toBe("101")
  })

  it("writes the width message of field_errors next to the width field after a refused preview", async () => {
    const server = fakeServer({ refusePreview: refuseOutOfBounds })
    mountGmWithoutMap()
    await setGenerationSettings({ custom: true, width: 101, height: 30 })
    await reroll()

    const field = within(requireGenerate()).getByLabelText(GENERATION.width)
    await waitFor(() => expect(describedText(field)).toContain(MESSAGES.width))
    expect(field.getAttribute("aria-invalid")).toBe("true")
    for (const { answer } of server.state.previews) expect(has(seedText(answer.seed))).toBe(false)
  })

  it("writes the height message of field_errors next to the height field of the blank grid, and leaves the screen", async () => {
    fakeServer({ refuseSave: refuseOutOfBounds })
    mountGmWithoutMap()
    const section = requireBlank()
    await pickCustom(section, 30, 0)

    await click(button(section, GENERATION.open_editor))

    const field = within(section).getByLabelText(GENERATION.height)
    await waitFor(() => expect(describedText(field)).toContain(MESSAGES.height))
    expect(field.getAttribute("aria-invalid")).toBe("true")
    expect(blankSection()).toBeTruthy()
    expect(callsTo(MAP_URL)).toHaveLength(1)
  })

  it("accepts the bounds 1 and 100: a 1 × 100 custom preview is drawn with these dimensions", async () => {
    fakeServer({ refusePreview: refuseOutOfBounds })
    mountGmWithoutMap()
    await setGenerationSettings({ custom: true, width: 1, height: 100 })
    await reroll()

    await waitFor(() => expect(gridStages()).toHaveLength(1))
    expect(drawnDimensions(singleGridStage())).toEqual({ width: 1, height: 100 })
    expect(has(MESSAGES.width)).toBe(false)
    expect(has(MESSAGES.height)).toBe(false)
  })

  it("accepts 100 × 1 and draws the preview with these dimensions", async () => {
    fakeServer({ refusePreview: refuseOutOfBounds })
    mountGmWithoutMap()
    await setGenerationSettings({ custom: true, width: 100, height: 1 })
    await reroll()

    await waitFor(() => expect(gridStages()).toHaveLength(1))
    const body = JSON.parse(callsTo(PREVIEW_URL).at(-1)[1].body)
    expect([String(body.width), String(body.height)]).toEqual(["100", "1"])
    expect(drawnDimensions(singleGridStage())).toEqual({ width: 100, height: 1 })
  })

  for (const [width, height] of PRESETS) {
    it(`asks a ${width} × ${height} preview for the preset ${width} × ${height} and draws it with these dimensions`, async () => {
      mountGmWithoutMap()
      await setGenerationSettings({ width, height })
      await reroll()

      const body = JSON.parse(callsTo(PREVIEW_URL).at(-1)[1].body)
      expect([String(body.width), String(body.height)]).toEqual([String(width), String(height)])
      await waitFor(() => expect(gridStages()).toHaveLength(1))
      expect(drawnDimensions(singleGridStage())).toEqual({ width, height })
    })
  }
})

// Trello 55viUnDv: the server refuses in 422 more cities than the grid holds
// (2 cities on 1 × 1). The message (any text of config/locales/fr.yml) arrives
// in field_errors.cities; the screen writes it next to the Villes control.
describe("Trello 55viUnDv, criterion 3: Étant donné l'écran de génération qui reçoit ce 422 / Quand le message s'affiche / Alors il est rendu près du champ Villes (lié au champ par aria-describedby, champ en aria-invalid) et aucun aperçu précédent n'est présenté comme valide", () => {
  const CAPACITY = "Une grille de 1 × 1 ne peut pas contenir plus de 1 ville."
  const refuseCapacity = (body) =>
    Number(body.width) * Number(body.height) < Number(body.cities) ? { errors: [CAPACITY], field_errors: { cities: [CAPACITY] } } : null

  // aria-invalid on the Villes group, or on its segments.
  const citiesInvalid = () => {
    const group = citiesGroup()
    return [group, ...within(group).queryAllByRole("button")].some((element) => element.getAttribute("aria-invalid") === "true")
  }

  it("writes the capacity message of field_errors.cities next to the Villes control, referenced by aria-describedby", async () => {
    fakeServer({ refusePreview: refuseCapacity })
    mountGmWithoutMap()
    await setGenerationSettings({ custom: true, width: 1, height: 1, cities: "2" })
    await reroll()

    await waitFor(() => expect(groupDescription(citiesGroup())).toContain(CAPACITY))
  })

  it("marks the Villes control aria-invalid while the capacity message is shown", async () => {
    fakeServer({ refusePreview: refuseCapacity })
    mountGmWithoutMap()
    await setGenerationSettings({ custom: true, width: 1, height: 1, cities: "2" })
    await reroll()

    await waitFor(() => expect(groupDescription(citiesGroup())).toContain(CAPACITY))
    expect(citiesInvalid()).toBe(true)
  })

  it("does not write the capacity message next to the width, height or density fields", async () => {
    fakeServer({ refusePreview: refuseCapacity })
    mountGmWithoutMap()
    await setGenerationSettings({ custom: true, width: 1, height: 1, cities: "2" })
    await reroll()

    await waitFor(() => expect(groupDescription(citiesGroup())).toContain(CAPACITY))
    const section = requireGenerate()
    expect(describedText(within(section).getByLabelText(GENERATION.width))).not.toContain(CAPACITY)
    expect(describedText(within(section).getByLabelText(GENERATION.height))).not.toContain(CAPACITY)
    expect(describedText(densitySlider())).not.toContain(CAPACITY)
  })

  it("presents no former draw as valid after the refusal, and saves nothing from it", async () => {
    const server = fakeServer({ refusePreview: refuseCapacity })
    mountGmWithoutMap()
    await setGenerationSettings({ width: 40, height: 30, cities: "2" })
    await reroll()
    const former = server.lastPreview().answer.seed
    await waitFor(() => expect(has(seedText(former))).toBe(true))

    await pickCustom(requireGenerate(), 1, 1)
    await reroll()
    await waitFor(() => expect(groupDescription(citiesGroup())).toContain(CAPACITY))

    expect(has(seedText(former))).toBe(false)
    expect(gridStages()).toHaveLength(0)
    const use = button(requireGenerate(), GENERATION.use)
    if (!use.disabled) await click(use)
    expect(callsTo(MAP_URL)).toHaveLength(0)
  })

  it("clears the message and the aria-invalid state once a possible draw is accepted (1 city on 1 × 1)", async () => {
    fakeServer({ refusePreview: refuseCapacity })
    mountGmWithoutMap()
    await setGenerationSettings({ custom: true, width: 1, height: 1, cities: "2" })
    await reroll()
    await waitFor(() => expect(groupDescription(citiesGroup())).toContain(CAPACITY))

    await click(within(citiesGroup()).getByRole("button", { name: "1" }))
    await reroll()

    await waitFor(() => expect(gridStages()).toHaveLength(1))
    expect(groupDescription(citiesGroup())).not.toContain(CAPACITY)
    expect(citiesInvalid()).toBe(false)
  })

  it("writes the capacity message next to the Villes control when the save itself is refused", async () => {
    fakeServer({ refuseSave: () => ({ errors: [CAPACITY], field_errors: { cities: [CAPACITY] } }) })
    mountGmWithoutMap()
    await setGenerationSettings({ width: 40, height: 30, cities: "2" })
    await reroll()
    await waitFor(() => expect(gridStages()).toHaveLength(1))

    await click(button(requireGenerate(), GENERATION.use))

    await waitFor(() => expect(groupDescription(citiesGroup())).toContain(CAPACITY))
    expect(citiesInvalid()).toBe(true)
    expect(generateSection()).toBeTruthy()
  })
})

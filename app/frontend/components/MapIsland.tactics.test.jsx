// Tactical combat on the table: the island draws the cells, the range and the
// effect the server computes, and sends the choices of the player.
import { act, fireEvent, render, screen, within } from "@testing-library/react"
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest"
import { labels as combatLabels } from "./combat/labels.fixture"
import MapIsland from "./MapIsland"

vi.mock("@rails/actioncable", () => ({
  createConsumer: () => ({ subscriptions: { create: () => ({ unsubscribe() {} }) }, disconnect() {} }),
}))

const names = ["cell", "cross", "circle", "line", "cone"]
const tactics = {
  title: "Attaque", title_of: "Attaque de %{name}", weapon: "Arme", no_choice: "Aucune", no_weapon: "Aucune arme.", choose_hint: "Choisissez.",
  damage: "Dégâts %{damage}", range: "Portée %{count}", targeted: "Ciblée", targets: "Cibles possibles", no_target: "Aucune cible.", distance: "à %{count}",
  help_cell: "Visez.", help_direction: "Orientez.", help_move: "Déplacez.", board: "Carte, visée", move_board: "Carte, déplacement",
  cell: "Colonne %{column}, ligne %{row}", reachable: "Accessible", unreachable: "Inaccessible", show: "Montrer au MJ", show_hint: "Le MJ seul.",
  shown: "Visée montrée.", failed: "Échec.", shown_title: "Visée de %{name}", shown_announcement: "%{name} vise : %{weapon}, %{count}.", pick: "PV",
  pick_label: "PV de %{name}", not_fighting: "Hors combat", close: "Fermer", outcome: "Effet", in_range: "À portée", out_of_range: "Hors de portée",
  touched_cells: "%{count} touchées", touched_names: "Touchés : %{names}", nobody: "Personne", relations: { self: "Vous", attacker: "Lanceur", ally: "Allié", foe: "Hostile" },
  direction: "Orientation", directions: { n: "Haut", ne: "Haut droite", e: "Droite", se: "Bas droite", s: "Bas", sw: "Bas gauche", w: "Gauche", nw: "Haut gauche" },
  shapes: Object.fromEntries(names.map((name) => [name, { name }])), legend: { title: "Légende", reach: "Case accessible" },
}
const labels = {
  region: "Carte de la partie", token_list: "Pions", token_cell: "%{label} : %{x}, %{y}", move_refused: "Refusé.",
  legend: { title: "Légende", terrain: "Terrain", wall: "Mur", city: "Ville", building: "Bâtiment", start_point: "Départ" },
  hud: { context_title: "Partie", mode: "Mode", exploration: "Exploration", combat: "Combat", vision: "Vision", vision_unavailable: "Vue.", actions: "Actions",
    selection_title: "Pions", selection_empty: "Aucun.", zoom: "Zoom", zoom_in: "Agrandir", zoom_out: "Réduire", zoom_level: "%{percent} %" },
  combat: {
    title: "Combat", round_status: "Round %{round}.", target: "Participant", actions_of: "Actions de %{name}", next_turn: "Tour suivant",
    actions_title: "Mes actions", action: "Action", bonus_action: "Action bonus", reaction: "Réaction", available: "disponible", used: "utilisée",
    hit_points_title: "PV", amount: "Montant", damage: "Dégâts", heal: "Soins", remove: "Retirer %{name}", add_title: "Ajouter", none_to_add: "Tous.",
    end: "Terminer", your_turn: "C'est votre tour", your_turn_announcement: "À vous.", announcement: "Tour de %{name}.",
    placement: "Placement", placement_status: "Phase de placement.", placement_close: "Commencer le premier tour", placement_gm_hint: "Placez.",
    placement_player_hint: "Choisissez votre case.", placement_announcement: "Placement ouvert.",
    initiative_order: combatLabels.initiative_order, movement: combatLabels.movement_meter, secret_badge: combatLabels.secret_badge, tactics,
  },
  creatures: { title: "Créatures", empty_bestiary: "Vide.", list: "Créatures", cell: "%{label} : %{x}, %{y}", remove: "Enlever %{name}", creature: "Créature" },
}

const MAP = { width: 6, height: 4, cells: Array.from({ length: 4 }, () => Array(6).fill("empty")) }
const TOKENS = [{ id: 1, x: 0, y: 0, label: "Alia", mine: true }]
const WOLF = { id: 5, x: 3, y: 0, label: "Loup 1", hit_points: { current: 5, max: 5, state: null } }
const ME = { participant_id: 101, hit_points: { current: 20, max: 20, state: null }, actions: {}, movement: { used: 0, max: 6, remaining: 6 } }
const BOW = { id: 1, name: "Arc", damage: "1d8", range: 4, range_type: "targeted", area_shape: null, area_size: null }
const BOMB = { id: 2, name: "Bombe", damage: "2d6", range: 4, range_type: "area", area_shape: "cross", area_size: 1 }
const SPEAR = { id: 3, name: "Lance", damage: null, range: 1, range_type: "area", area_shape: "line", area_size: 3 }
const ROW = [0, 1, 2, 3, 4].map((x) => [x, 0])

const playerCombat = (phase = "turns") => ({ round: 1, phase, participants: [
  { id: 101, name: "Alia", kind: "player", current: phase === "turns" }, { id: 102, name: "Loup 1", kind: "hostile", current: false }] })
const gmParticipant = (values) => ({ initiative: 1, tied_with: [], hit_points: { current: 5, max: 5, state: null }, actions: {}, movement: { remaining: 6 }, ...values })
const gmCombat = (current = 101) => ({ round: 1, phase: "turns", participants: [
  gmParticipant({ id: 101, name: "Alia", kind: "player", character_id: 11, creature_token_id: null, current: current === 101 }),
  gmParticipant({ id: 102, name: "Loup 1", kind: "hostile", character_id: null, creature_token_id: 5, current: current === 102 })] })

// Server double: the answer of each combat read, and every request received.
let requests
function answer(url, method, body) {
  if (url.endsWith("/reachable_cells")) return { cells: [[1, 0], [1, 1]] }
  if (url.endsWith("/weapons")) return { weapons: [BOW, BOMB, SPEAR] }
  if (url.includes("/targeting")) return { range: 4, cells: ROW, targets: [102] }
  if (url.includes("/area")) return { cells: [[3, 0], [2, 0]], touched: [102] }
  if (method === "PATCH") return { event: "token_moved", token_id: 1, x: body.x, y: body.y, movement: { used: 1, max: 6, remaining: 5 } }
  return {}
}

beforeEach(() => {
  vi.useFakeTimers()
  requests = []
  global.fetch = vi.fn(async (url, { method, body }) => {
    const sent = body && JSON.parse(body)
    requests.push({ url, method, body: sent })
    return { ok: true, status: 200, json: async () => answer(url, method, sent) }
  })
})
afterEach(() => {
  vi.useRealTimers()
  delete global.fetch
})

// Twice: an answer may lead to the next question (range, then area).
const settle = async () => {
  await act(async () => vi.advanceTimersByTimeAsync(200))
  await act(async () => vi.advanceTimersByTimeAsync(200))
}

async function mount(role, initial, props = {}) {
  const channels = {}
  const consumer = { subscriptions: { create: ({ channel }, callbacks) => ((channels[channel] = callbacks), { unsubscribe() {} }) }, disconnect() {} }
  const createCable = () => consumer
  const view = render(<MapIsland partyId={7} role={role} labels={labels} createCable={createCable} mapPublished {...props} />)
  act(() => channels.PartyChannel.received({ event: "initial_state", map: MAP, tokens: TOKENS, creature_tokens: [WOLF], ...initial }))
  await settle()
  return { ...view, channels, send: (message) => act(() => channels.PartyChannel.received(message)) }
}

const player = (phase) => mount("player", { combat: { ...playerCombat(phase), me: ME } })
const gm = (combat = gmCombat()) => mount("gm", { combat }, { characters: [{ id: 11, name: "Alia", token_id: 1 }] })
const choose = async (id) => {
  fireEvent.change(screen.getByLabelText("Arme"), { target: { value: String(id) } })
  await settle()
}
const count = (container, selector) => container.querySelectorAll(`.combat-board ${selector}`).length
const statuses = () => screen.getAllByRole("status").map((element) => element.textContent)

describe("cells of the move", () => {
  it("draws the cells of the server during the player's turn and moves there with the keys", async () => {
    const { container } = await player()
    expect(count(container, ".zone-reach")).toBe(2)

    const board = screen.getByRole("application", { name: "Carte, déplacement" })
    fireEvent.keyDown(board, { key: "ArrowDown" })
    expect(statuses()).toContain("Colonne 1, ligne 2. Inaccessible")
    fireEvent.keyDown(board, { key: "ArrowRight" })
    expect(statuses()).toContain("Colonne 2, ligne 2. Accessible")
    await act(async () => fireEvent.keyDown(board, { key: "Enter" }))
    expect(requests).toContainEqual({ url: "/parties/7/token_positions/1", method: "PATCH", body: { x: 1, y: 1 } })
  })

  it("asks nothing and draws nothing out of his turn", async () => {
    const combat = playerCombat()
    combat.participants.forEach((entry) => (entry.current = entry.id === 102))
    const { container } = await mount("player", { combat: { ...combat, me: ME } })
    expect(count(container, ".zone-reach")).toBe(0)
    expect(requests.map(({ url }) => url)).not.toContain("/parties/7/combat/reachable_cells")
    expect(screen.queryByLabelText("Arme")).toBeNull()
  })

  it("offers the cells of the placement phase without any weapon", async () => {
    const { container } = await player("placement")
    expect(count(container, ".zone-reach")).toBe(2)
    expect(screen.getAllByText("Choisissez votre case.").length).toBeGreaterThan(0)
    expect(screen.queryByLabelText("Arme")).toBeNull()
  })
})

describe("aim of a weapon", () => {
  it("aims a targeted weapon at the first possible target and shows it to the game master", async () => {
    const { container } = await player()
    await choose(BOW.id)
    expect(screen.getByRole("button", { name: /Loup 1/, pressed: true })).toBeTruthy()
    expect(count(container, ".zone-cell")).toBe(1)
    expect(requests.some(({ url }) => url.includes("/area"))).toBe(false)

    await act(async () => fireEvent.click(screen.getByRole("button", { name: "Montrer au MJ" })))
    expect(requests).toContainEqual({ url: "/parties/7/combat/aim", method: "POST", body: { armory_id: 1, x: 3, y: 0 } })
    expect(statuses()).toContain("Visée montrée.")
  })

  it("draws the area the server answers and refuses to show an aim out of range", async () => {
    const { container } = await player()
    await choose(BOMB.id)
    expect(requests.at(-1).url).toBe("/parties/7/combat/area?armory_id=2&x=3&y=0")
    expect(count(container, ".zone-cell")).toBe(2)

    const board = screen.getByRole("application", { name: "Carte, visée" })
    fireEvent.keyDown(board, { key: "ArrowDown" })
    await settle()
    expect(count(container, ".zone-cell")).toBe(0)
    expect(screen.getByRole("button", { name: "Montrer au MJ" }).disabled).toBe(true)
    expect(statuses()).toContain("Colonne 4, ligne 2. Hors de portée. Personne")
  })

  it("turns a line with the compass or the keys", async () => {
    await player()
    await choose(SPEAR.id)
    fireEvent.click(screen.getByRole("button", { name: "Bas" }))
    await settle()
    expect(requests.at(-1).url).toBe("/parties/7/combat/area?armory_id=3&direction=s")
    fireEvent.keyDown(screen.getByRole("application"), { key: "ArrowRight" })
    await settle()
    expect(requests.at(-1).url).toBe("/parties/7/combat/area?armory_id=3&direction=sw")
  })
})

describe("the game master", () => {
  it("gets the options of the current participant, a creature included, with nothing to show", async () => {
    const { container } = await gm(gmCombat(102))
    expect(count(container, ".zone-reach")).toBe(2)
    await choose(BOW.id)
    expect(screen.getByRole("heading", { name: "Attaque de Loup 1" })).toBeTruthy()
    expect(screen.queryByRole("button", { name: "Montrer au MJ" })).toBeNull()
  })

  const AIM = { participant_id: 101, weapon: { id: 2, name: "Bombe", damage: "2d6" }, cell: [3, 0], direction: null, cells: [[3, 0], [2, 0]],
    touched: [{ name: "Loup 1", participant_id: 102, character_id: null, creature_token_id: 5 }, { name: "Goule 1", participant_id: null, character_id: null, creature_token_id: 9 }] }

  it("sees the aim a player shows, chooses a touched participant, and loses it when the turn passes", async () => {
    const { container, send } = await gm()
    send({ event: "aim_shown", aim: AIM })
    const panel = screen.getByRole("region", { name: "Visée de Alia" })
    expect(within(panel).getByText("Goule 1")).toBeTruthy()
    expect(within(panel).getByText("Hors combat")).toBeTruthy()
    expect(count(container, ".zone-cell")).toBe(2)

    fireEvent.click(within(panel).getByRole("button", { name: "PV de Loup 1" }))
    expect(screen.getByLabelText("Participant").value).toBe("102")

    send({ event: "combat_updated", combat: gmCombat(102) })
    expect(screen.queryByRole("region", { name: "Visée de Alia" })).toBeNull()
  })

  it("closes the placement phase", async () => {
    const combat = { ...gmCombat(0), phase: "placement" }
    await gm(combat)
    await act(async () => fireEvent.click(screen.getByRole("button", { name: "Commencer le premier tour" })))
    expect(requests.at(-1)).toMatchObject({ url: "/parties/7/combat/placement", method: "DELETE" })
  })
})

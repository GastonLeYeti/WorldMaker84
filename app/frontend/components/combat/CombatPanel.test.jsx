// Game master combat panel: every change is an HTTP request with the CSRF
// token, the panel shows what the server answers.
import { act, fireEvent, render, screen, within } from "@testing-library/react"
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest"
import CombatPanel from "./CombatPanel"

const labels = {
  title: "Combat", start_title: "Participants", start: "Lancer l'initiative", no_fighter: "Aucun pion ni créature sur la carte.",
  next_turn: "Tour suivant", target: "Participant", actions_title: "Mes actions", actions_of: "Actions de %{name}",
  action: "Action", bonus_action: "Action bonus", reaction: "Réaction", available: "disponible", used: "utilisée",
  hit_points_title: "Points de vie", amount: "Montant", damage: "Dégâts", heal: "Soins", remove: "Retirer %{name} du combat",
  add_title: "Ajouter un participant", add_choose: "Choisir…", add: "Ajouter", none_to_add: "Tous les présents combattent déjà.",
  end: "Terminer le combat", end_confirm: "Terminer le combat ?", end_confirmed: "Terminer", cancel: "Annuler", failed: "Échec.",
  initiative_order: {
    title: "Ordre d'initiative", round: "Round %{round}", current: "Tour en cours", initiative: "Initiative %{total}", tie: "Égalité",
    tie_hint: "Égalité parfaite : le MJ choisit l'ordre.", move_earlier: "Passer %{name} avant", move_later: "Passer %{name} après",
    hp: "PV %{current} sur %{max}", hp_value: "%{current} / %{max}", empty: "Aucun participant.",
    states: { wounded: "Blessé", critical: "Critique", down: "À terre" },
  },
}

const characters = [{ id: 11, name: "Alia", token_id: 1 }, { id: 12, name: "Brom", token_id: 2 }, { id: 13, name: "Cael", token_id: null }]
const tokens = [{ id: 1, x: 0, y: 0, label: "Alia" }, { id: 2, x: 1, y: 0, label: "Brom" }]
const creatureTokens = [{ id: 5, x: 3, y: 3, label: "Loup des brumes 1", hit_points: { current: 22, max: 22, state: null } }]

const participant = (values) => ({
  kind: "player", initiative: 12, current: false, tied_with: [], creature_token_id: null,
  hit_points: { current: 20, max: 20, state: null }, actions: { action: false, bonus_action: false, reaction: false },
  movement: { used: 0, max: 6 }, ...values,
})
const COMBAT = {
  round: 2,
  participants: [
    participant({ id: 101, name: "Alia", character_id: 11, current: true, tied_with: [102] }),
    participant({ id: 102, name: "Brom", character_id: 12, tied_with: [101] }),
  ],
}

const jsonResponse = (status, body) => ({ ok: status < 400, status, json: async () => body })
const calls = () => fetch.mock.calls.map(([url, options]) => ({ url, method: options.method, body: options.body && JSON.parse(options.body), csrf: options.headers["X-CSRF-Token"] }))

function mount(props = {}) {
  const onCombat = vi.fn()
  const onError = vi.fn()
  render(<CombatPanel partyId={7} combat={null} characters={characters} tokens={tokens} creatureTokens={creatureTokens} labels={labels} onCombat={onCombat} onError={onError} {...props} />)
  return { onCombat, onError }
}

beforeEach(() => {
  const meta = document.createElement("meta")
  meta.setAttribute("name", "csrf-token")
  meta.setAttribute("content", "token-123")
  document.head.appendChild(meta)
  global.fetch = vi.fn(async () => jsonResponse(200, { combat: COMBAT }))
})

afterEach(() => {
  document.head.querySelector('meta[name="csrf-token"]')?.remove()
  delete global.fetch
})

describe("CombatPanel without combat", () => {
  it("lists the characters with a pawn and the creatures, all checked, never a character off the map", () => {
    mount()
    const boxes = screen.getAllByRole("checkbox")
    expect(boxes.map((box) => box.labels[0].textContent)).toEqual(["Alia", "Brom", "Loup des brumes 1"])
    expect(boxes.every((box) => box.checked)).toBe(true)
  })

  it("starts the combat with the checked participants and shows the answer of the server", async () => {
    const { onCombat } = mount()
    fireEvent.click(screen.getByRole("checkbox", { name: "Brom" }))
    await act(async () => fireEvent.click(screen.getByRole("button", { name: "Lancer l'initiative" })))
    expect(calls()).toEqual([{ url: "/parties/7/combat", method: "POST", body: { character_ids: [11], creature_token_ids: [5] }, csrf: "token-123" }])
    expect(onCombat).toHaveBeenCalledWith(COMBAT)
  })

  it("says so when nobody stands on the map", () => {
    mount({ tokens: [], creatureTokens: [] })
    expect(screen.getByText(labels.no_fighter)).toBeTruthy()
    expect(screen.queryByRole("button", { name: "Lancer l'initiative" })).toBeNull()
  })

  it("writes the refusal of the server", async () => {
    global.fetch = vi.fn(async () => jsonResponse(422, { errors: ["Un combat est déjà en cours dans cette partie."] }))
    const { onError } = mount()
    await act(async () => fireEvent.click(screen.getByRole("button", { name: "Lancer l'initiative" })))
    expect(onError).toHaveBeenLastCalledWith("Un combat est déjà en cours dans cette partie.")
  })
})

describe("CombatPanel during a combat", () => {
  it("shows the round, the order with the totals and hit points, and passes the turn", async () => {
    mount({ combat: COMBAT })
    expect(screen.getByText("Round 2")).toBeTruthy()
    expect(screen.getAllByLabelText("Initiative 12")).toHaveLength(2)
    await act(async () => fireEvent.click(screen.getByRole("button", { name: "Tour suivant" })))
    expect(calls()[0]).toMatchObject({ url: "/parties/7/combat/next_turn", method: "POST" })
  })

  it("reorders a tie by sending the whole new order", async () => {
    mount({ combat: COMBAT })
    await act(async () => fireEvent.click(screen.getByRole("button", { name: "Passer Brom avant" })))
    expect(calls()[0]).toMatchObject({ url: "/parties/7/combat/order", method: "PATCH", body: { participant_ids: [102, 101] } })
  })

  it("checks an action of the chosen participant and keeps the answered state", async () => {
    global.fetch = vi.fn(async () => jsonResponse(200, { actions: { action: true, bonus_action: false, reaction: false } }))
    const { onCombat } = mount({ combat: COMBAT })
    fireEvent.change(screen.getByLabelText("Participant"), { target: { value: "102" } })
    const group = screen.getByRole("group", { name: "Actions de Brom" })
    await act(async () => fireEvent.click(within(group).getByRole("checkbox", { name: "Action disponible" })))
    expect(calls()[0]).toMatchObject({ url: "/parties/7/combat/participants/102", method: "PATCH", body: { action_used: true } })
    expect(onCombat.mock.calls.at(-1)[0].participants[1].actions.action).toBe(true)
  })

  it("applies damage to the sheet of a character participant", async () => {
    global.fetch = vi.fn(async () => jsonResponse(200, { hit_points: { current: 12, max: 20, state: "wounded" } }))
    const { onCombat } = mount({ combat: COMBAT })
    fireEvent.change(screen.getByLabelText("Montant"), { target: { value: "8" } })
    await act(async () => fireEvent.click(screen.getByRole("button", { name: "Dégâts — Alia" })))
    expect(calls()[0]).toMatchObject({ url: "/parties/7/characters/11/hit_points", method: "PATCH", body: { change: "damage", amount: "8" } })
    expect(onCombat.mock.calls.at(-1)[0].participants[0].hit_points.state).toBe("wounded")
  })

  it("applies healing to a creature instance through its own route", async () => {
    const combat = { round: 1, participants: [participant({ id: 103, name: "Loup des brumes 1", kind: "hostile", character_id: null, creature_token_id: 5, current: true })] }
    global.fetch = vi.fn(async () => jsonResponse(200, { hit_points: { current: 20, max: 20, state: null } }))
    mount({ combat })
    fireEvent.change(screen.getByLabelText("Montant"), { target: { value: "3" } })
    await act(async () => fireEvent.click(screen.getByRole("button", { name: "Soins — Loup des brumes 1" })))
    expect(calls()[0]).toMatchObject({ url: "/parties/7/creature_tokens/5/hit_points", body: { change: "heal", amount: "3" } })
  })

  it("adds a fighter present on the map who does not fight yet", async () => {
    mount({ combat: COMBAT })
    const select = screen.getByLabelText("Ajouter un participant")
    expect(within(select).getAllByRole("option").map((option) => option.textContent)).toEqual(["Choisir…", "Loup des brumes 1"])
    fireEvent.change(select, { target: { value: "creature-5" } })
    await act(async () => fireEvent.click(screen.getByRole("button", { name: "Ajouter" })))
    expect(calls()[0]).toMatchObject({ url: "/parties/7/combat/participants", method: "POST", body: { creature_token_id: 5 } })
  })

  it("removes the chosen participant", async () => {
    mount({ combat: COMBAT })
    await act(async () => fireEvent.click(screen.getByRole("button", { name: "Retirer Alia du combat" })))
    expect(calls()[0]).toMatchObject({ url: "/parties/7/combat/participants/101", method: "DELETE" })
  })

  it("ends the combat only after a confirmation", async () => {
    global.fetch = vi.fn(async () => ({ ok: true, status: 204, json: async () => ({}) }))
    const { onCombat } = mount({ combat: COMBAT })
    fireEvent.click(screen.getByRole("button", { name: "Terminer le combat" }))
    expect(fetch).not.toHaveBeenCalled()
    await act(async () => fireEvent.click(screen.getByRole("button", { name: "Terminer" })))
    expect(calls()[0]).toMatchObject({ url: "/parties/7/combat", method: "DELETE" })
    expect(onCombat).toHaveBeenLastCalledWith(null)
  })
})

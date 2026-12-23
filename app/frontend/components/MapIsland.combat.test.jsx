// Combat on the table: the island follows the PartyChannel (combat_updated,
// creature_tokens_updated) and, for a player, his personal PlayerCombatChannel
// (his own values under `me`); the turn is announced in a live region.
import { act, render, screen, within } from "@testing-library/react"
import Konva from "konva"
import { describe, expect, it, vi } from "vitest"
import MapIsland from "./MapIsland"

vi.mock("@rails/actioncable", () => ({
  createConsumer: () => ({ subscriptions: { create: () => ({ unsubscribe() {} }) }, disconnect() {} }),
}))

const initiativeOrder = {
  title: "Ordre d'initiative", round: "Round %{round}", current: "Tour en cours", initiative: "Initiative %{total}", tie: "Égalité",
  tie_hint: "Égalité.", move_earlier: "Passer %{name} avant", move_later: "Passer %{name} après",
  hp: "PV %{current} sur %{max}", hp_value: "%{current} / %{max}", empty: "Aucun participant.",
  states: { wounded: "Blessé", critical: "Critique", down: "À terre" },
}
const labels = {
  region: "Carte de la partie", token_list: "Pions sur la carte", token_cell: "%{label} : colonne %{x}, ligne %{y}", move_refused: "Refusé.",
  legend: { title: "Légende", terrain: "Terrain", wall: "Mur", city: "Ville", building: "Bâtiment", start_point: "Départ" },
  hud: {
    context_title: "Partie", mode: "Mode de jeu", exploration: "Exploration", combat: "Combat", combat_unavailable: "Indisponible.",
    vision: "Vision", vision_unavailable: "Vue.", actions: "Actions", selection_title: "Pions", selection_empty: "Aucun pion.",
    zoom: "Zoom", zoom_in: "Agrandir", zoom_out: "Réduire", zoom_level: "%{percent} %",
  },
  combat: {
    title: "Combat", start_title: "Participants", start: "Lancer l'initiative", start_hint: "Le MJ démarre un combat.", player_hint: "Le MJ décide.",
    round_status: "Combat en cours, round %{round}.", no_fighter: "Personne.", next_turn: "Tour suivant", target: "Participant",
    actions_title: "Mes actions", actions_of: "Actions de %{name}", action: "Action", bonus_action: "Action bonus", reaction: "Réaction",
    available: "disponible", used: "utilisée", hit_points_title: "Points de vie", amount: "Montant", damage: "Dégâts", heal: "Soins",
    remove: "Retirer %{name} du combat", add_title: "Ajouter un participant", add_choose: "Choisir…", add: "Ajouter", none_to_add: "Tous.",
    end: "Terminer le combat", end_confirm: "Sûr ?", end_confirmed: "Terminer", cancel: "Annuler", your_turn: "C'est votre tour",
    your_turn_announcement: "Round %{round} : c'est votre tour.", announcement: "Round %{round} : tour de %{name}.", ended: "Le combat est terminé.",
    failed: "Échec.", initiative_order: initiativeOrder, movement: { title: "Déplacement", value: "%{remaining} / %{total} cases", exhausted: "Épuisé" },
  },
  creatures: {
    title: "Créatures", creature: "Créature du bestiaire", creature_option: "%{name} (%{hit_points} PV)", column: "Colonne", row: "Ligne",
    place: "Poser sur la carte", place_hint: "Touchez une case.", list: "Créatures sur la carte", cell: "%{label} : colonne %{x}, ligne %{y}",
    move_hint: "Flèches", remove: "Retirer %{name} de la carte", empty_bestiary: "Vide.", failed: "Échec.",
  },
}

const MAP = { width: 6, height: 4, cells: Array.from({ length: 4 }, () => Array(6).fill("empty")) }
const TOKENS = [{ id: 1, x: 0, y: 0, label: "Alia" }]
const WOLF = { id: 5, x: 3, y: 2, label: "Loup des brumes 1" }
const tableCombat = (current) => ({
  round: 1,
  participants: [
    { id: 101, name: "Alia", kind: "player", current: current === 101 },
    { id: 102, name: "Loup des brumes 1", kind: "hostile", current: current === 102 },
  ],
})
const ME = { participant_id: 101, hit_points: { current: 20, max: 20, state: null }, actions: { action: false, bonus_action: false, reaction: false }, movement: { used: 0, max: 6, remaining: 6 } }

// Fake consumer recording each subscription by channel.
function fakeCable() {
  const channels = {}
  const consumer = {
    subscriptions: { create: vi.fn((identifier, callbacks) => ((channels[identifier.channel] = callbacks), { unsubscribe: vi.fn() })) },
    disconnect: vi.fn(),
  }
  return { channels, createCable: () => consumer, consumer }
}

function mount(role, initial, props = {}) {
  const cable = fakeCable()
  render(<MapIsland partyId={7} role={role} labels={labels} createCable={cable.createCable} mapPublished {...props} />)
  act(() => cable.channels.PartyChannel.received({ event: "initial_state", map: MAP, tokens: TOKENS, ...initial }))
  return cable
}

const send = (cable, channel, message) => act(() => cable.channels[channel].received(message))
const status = () => screen.getAllByRole("status").find((element) => element.getAttribute("aria-live") === "polite" && element.classList.contains("ds-visually-hidden"))
const hostilePawns = () => Konva.stages.at(-1).find(".token").filter((node) => String(node.getAttr("tokenId")).startsWith("creature-"))

describe("MapIsland combat, player", () => {
  it("subscribes to his personal combat stream besides the party channel", () => {
    const cable = mount("player", {})
    const channels = cable.consumer.subscriptions.create.mock.calls.map(([identifier]) => identifier)
    expect(channels).toContainEqual({ channel: "PlayerCombatChannel", party_id: 7 })
    expect(channels).toContainEqual({ channel: "PartyChannel", party_id: 7 })
  })

  it("shows nothing of a combat outside one, and the mode says who starts it", () => {
    mount("player", {})
    expect(screen.queryByRole("region", { name: "Combat" })).toBeNull()
    expect(screen.getByText("Le MJ décide.")).toBeTruthy()
  })

  it("shows the order, his turn and his values from the initial state, then follows the broadcasts", () => {
    const cable = mount("player", { combat: { ...tableCombat(101), me: ME } })
    const panel = screen.getByRole("region", { name: "Combat" })
    expect(within(panel).getByText("C'est votre tour")).toBeTruthy()
    expect(within(panel).getByText("6 / 6 cases")).toBeTruthy()
    expect(status().textContent).toBe("Round 1 : c'est votre tour.")

    // The table broadcast carries no `me`: the own values stay.
    send(cable, "PartyChannel", { event: "combat_updated", combat: tableCombat(102) })
    expect(within(panel).queryByText("C'est votre tour")).toBeNull()
    expect(within(panel).getByText("20 / 20")).toBeTruthy()
    expect(status().textContent).toBe("Round 1 : tour de Loup des brumes 1.")

    // The personal stream brings the damage.
    send(cable, "PlayerCombatChannel", { event: "combat_updated", combat: { ...tableCombat(102), me: { ...ME, hit_points: { current: 4, max: 20, state: "critical" } } } })
    expect(within(panel).getByText("Critique")).toBeTruthy()
  })

  it("announces the end of the combat and hides the panel", () => {
    const cable = mount("player", { combat: { ...tableCombat(101), me: ME } })
    send(cable, "PartyChannel", { event: "combat_updated", combat: null })
    expect(screen.queryByRole("region", { name: "Combat" })).toBeNull()
    expect(status().textContent).toBe("Le combat est terminé.")
  })

  it("draws the visible creatures as hostile pawns, and drops one that leaves the sight", () => {
    const cable = mount("player", { creature_tokens: [WOLF] })
    expect(hostilePawns()).toHaveLength(1)
    send(cable, "PartyChannel", { event: "creature_tokens_updated", creature_tokens: [] })
    expect(hostilePawns()).toHaveLength(0)
  })
})

describe("MapIsland combat, game master", () => {
  const gmCombat = {
    round: 2,
    participants: [
      { id: 101, name: "Alia", kind: "player", initiative: 15, current: true, tied_with: [], character_id: 11, creature_token_id: null, hit_points: { current: 20, max: 20, state: null }, actions: { action: false, bonus_action: false, reaction: false }, movement: { used: 0, max: 6, remaining: 6 } },
    ],
  }
  const props = { characters: [{ id: 11, name: "Alia", token_id: 1 }], creatures: [{ id: 3, name: "Loup des brumes", hit_points: 22 }] }

  it("never subscribes to a personal combat stream", () => {
    const cable = mount("gm", {}, props)
    expect(cable.consumer.subscriptions.create.mock.calls.map(([identifier]) => identifier.channel)).toEqual(["PartyChannel"])
  })

  it("offers to start a combat with the fighters on the map, and the creatures panel", () => {
    mount("gm", { creature_tokens: [{ ...WOLF, hit_points: { current: 22, max: 22, state: null } }] }, props)
    const panel = screen.getByRole("region", { name: "Combat" })
    expect(within(panel).getAllByRole("checkbox").map((box) => box.labels[0].textContent)).toEqual(["Alia", "Loup des brumes 1"])
    expect(screen.getByRole("region", { name: "Créatures" })).toBeTruthy()
  })

  it("switches the mode and the panel to the combat broadcast", () => {
    const cable = mount("gm", {}, props)
    send(cable, "PartyChannel", { event: "combat_updated", combat: gmCombat })
    const context = screen.getByRole("region", { name: "Partie" })
    expect(within(context).getByRole("button", { name: "Combat" }).getAttribute("aria-pressed")).toBe("true")
    expect(within(context).getByText("Combat en cours, round 2.")).toBeTruthy()
    expect(screen.getByRole("button", { name: "Tour suivant" })).toBeTruthy()
  })

  it("fills the cell of the creature form from a press on the map", () => {
    mount("gm", {}, props)
    const stage = Konva.stages.at(-1)
    const cellSize = stage.width() / MAP.width
    act(() => {
      stage.setPointersPositions({ clientX: cellSize * 4.5, clientY: cellSize * 1.5 })
      stage.fire("click", { target: stage })
    })
    expect(screen.getByLabelText("Colonne").value).toBe("5")
    expect(screen.getByLabelText("Ligne").value).toBe("2")
  })
})

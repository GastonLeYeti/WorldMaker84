// Combat seen by a player: order and names, his own values only.
import { act, fireEvent, render, screen } from "@testing-library/react"
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest"
import PlayerCombatPanel from "./PlayerCombatPanel"

const labels = {
  title: "Combat", your_turn: "C'est votre tour", hit_points_title: "Points de vie", actions_title: "Mes actions",
  action: "Action", bonus_action: "Action bonus", reaction: "Réaction", available: "disponible", used: "utilisée", failed: "Échec.",
  initiative_order: {
    title: "Ordre d'initiative", round: "Round %{round}", current: "Tour en cours", initiative: "Initiative %{total}", tie: "Égalité",
    hp: "PV %{current} sur %{max}", hp_value: "%{current} / %{max}", empty: "Aucun participant.",
    states: { wounded: "Blessé", critical: "Critique", down: "À terre" },
  },
  movement: { title: "Déplacement", value: "%{remaining} / %{total} cases", exhausted: "Déplacement épuisé" },
}

const combat = (currentId) => ({
  round: 3,
  participants: [
    { id: 1, name: "Alia", kind: "player", current: currentId === 1 },
    { id: 2, name: "Loup des brumes 1", kind: "hostile", current: currentId === 2 },
  ],
})
const me = { participant_id: 1, hit_points: { current: 4, max: 20, state: "critical" }, actions: { action: true, bonus_action: false, reaction: false }, movement: { used: 2, max: 6, remaining: 4 } }

beforeEach(() => {
  global.fetch = vi.fn(async () => ({ ok: true, status: 200, json: async () => ({ actions: { action: true, bonus_action: true, reaction: false } }) }))
})
afterEach(() => delete global.fetch)

describe("PlayerCombatPanel", () => {
  it("shows the order by names, the round, and no initiative total", () => {
    render(<PlayerCombatPanel partyId={7} combat={combat(2)} me={me} labels={labels} onMe={() => {}} onError={() => {}} />)
    expect(screen.getByText("Round 3")).toBeTruthy()
    expect(screen.getByText("Loup des brumes 1")).toBeTruthy()
    expect(screen.queryByLabelText(/Initiative/)).toBeNull()
  })

  it("says it is his turn and shows the cells left only during his turn", () => {
    const { rerender } = render(<PlayerCombatPanel partyId={7} combat={combat(1)} me={me} labels={labels} onMe={() => {}} onError={() => {}} />)
    expect(screen.getByText("C'est votre tour")).toBeTruthy()
    expect(screen.getByText("4 / 6 cases")).toBeTruthy()
    rerender(<PlayerCombatPanel partyId={7} combat={combat(2)} me={me} labels={labels} onMe={() => {}} onError={() => {}} />)
    expect(screen.queryByText("C'est votre tour")).toBeNull()
    expect(screen.queryByText("4 / 6 cases")).toBeNull()
  })

  it("shows the remaining cells given by the server, without computing them", () => {
    const served = { ...me, movement: { used: 2, max: 6, remaining: 3 } }
    render(<PlayerCombatPanel partyId={7} combat={combat(1)} me={served} labels={labels} onMe={() => {}} onError={() => {}} />)
    expect(screen.getByText("3 / 6 cases")).toBeTruthy()
    expect(screen.queryByText("4 / 6 cases")).toBeNull()
  })

  it("shows the movement exhausted when the server gives remaining 0", () => {
    const served = { ...me, movement: { used: 2, max: 6, remaining: 0 } }
    render(<PlayerCombatPanel partyId={7} combat={combat(1)} me={served} labels={labels} onMe={() => {}} onError={() => {}} />)
    expect(screen.getByText("0 / 6 cases")).toBeTruthy()
    expect(screen.getByText("Déplacement épuisé")).toBeTruthy()
  })

  it("shows his hit points with the state written", () => {
    render(<PlayerCombatPanel partyId={7} combat={combat(2)} me={me} labels={labels} onMe={() => {}} onError={() => {}} />)
    expect(screen.getByText("4 / 20")).toBeTruthy()
    expect(screen.getByText("Critique")).toBeTruthy()
  })

  it("checks his own action through his participant and keeps the answered state", async () => {
    const onMe = vi.fn()
    render(<PlayerCombatPanel partyId={7} combat={combat(1)} me={me} labels={labels} onMe={onMe} onError={() => {}} />)
    await act(async () => fireEvent.click(screen.getByRole("checkbox", { name: "Action bonus disponible" })))
    const [url, options] = fetch.mock.calls[0]
    expect(url).toBe("/parties/7/combat/participants/1")
    expect(JSON.parse(options.body)).toEqual({ bonus_action_used: true })
    expect(onMe).toHaveBeenCalledWith({ actions: { action: true, bonus_action: true, reaction: false } })
  })

  it("shows no own values to a player whose character does not fight", () => {
    render(<PlayerCombatPanel partyId={7} combat={combat(1)} me={null} labels={labels} onMe={() => {}} onError={() => {}} />)
    expect(screen.queryByRole("checkbox")).toBeNull()
    expect(screen.queryByText("C'est votre tour")).toBeNull()
  })
})

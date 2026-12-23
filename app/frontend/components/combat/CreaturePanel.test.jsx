// Creatures on the map, game master: place, move, remove over HTTP.
import { act, fireEvent, render, screen } from "@testing-library/react"
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest"
import CreaturePanel from "./CreaturePanel"

const labels = {
  title: "Créatures", creature: "Créature du bestiaire", creature_option: "%{name} (%{hit_points} PV)", column: "Colonne", row: "Ligne",
  place: "Poser sur la carte", place_hint: "Touchez une case.", list: "Créatures sur la carte", cell: "%{label} : colonne %{x}, ligne %{y}",
  move_hint: "Flèches", remove: "Retirer %{name} de la carte", empty_bestiary: "Le bestiaire de l'univers est vide.", failed: "Échec.",
}
const hpLabels = { hp: "PV %{current} sur %{max}", hp_value: "%{current} / %{max}", states: { wounded: "Blessé", critical: "Critique", down: "À terre" } }
const creatures = [{ id: 3, name: "Goule", hit_points: 18 }, { id: 4, name: "Loup des brumes", hit_points: 22 }]
const token = { id: 9, x: 2, y: 1, label: "Goule 1", hit_points: { current: 9, max: 18, state: "wounded" } }

function mount(props = {}) {
  const handlers = { onSaved: vi.fn(), onRemoved: vi.fn(), onError: vi.fn() }
  const view = render(<CreaturePanel partyId={7} creatures={creatures} creatureTokens={[token]} pickedCell={null} labels={labels} hpLabels={hpLabels} {...handlers} {...props} />)
  return { ...handlers, view }
}
const body = (index = 0) => JSON.parse(fetch.mock.calls[index][1].body)

beforeEach(() => {
  global.fetch = vi.fn(async () => ({ ok: true, status: 201, json: async () => ({ creature_token: { id: 10, x: 4, y: 0, label: "Loup des brumes 1", hit_points: { current: 22, max: 22, state: null } } }) }))
})
afterEach(() => delete global.fetch)

describe("CreaturePanel", () => {
  it("places the chosen creature on the cell typed, counted from 1 on screen and from 0 for the server", async () => {
    const { onSaved } = mount()
    fireEvent.change(screen.getByLabelText("Créature du bestiaire"), { target: { value: "4" } })
    fireEvent.change(screen.getByLabelText("Colonne"), { target: { value: "5" } })
    fireEvent.change(screen.getByLabelText("Ligne"), { target: { value: "1" } })
    await act(async () => fireEvent.click(screen.getByRole("button", { name: "Poser sur la carte" })))
    expect(fetch.mock.calls[0][0]).toBe("/parties/7/creature_tokens")
    expect(body()).toEqual({ creature_id: 4, x: 4, y: 0 })
    expect(onSaved).toHaveBeenCalledWith(expect.objectContaining({ id: 10 }))
  })

  it("fills the cell from a press on the map", () => {
    const { view } = mount()
    view.rerender(<CreaturePanel partyId={7} creatures={creatures} creatureTokens={[token]} pickedCell={{ x: 6, y: 2 }} labels={labels} hpLabels={hpLabels} onSaved={() => {}} onRemoved={() => {}} onError={() => {}} />)
    expect(screen.getByLabelText("Colonne").value).toBe("7")
    expect(screen.getByLabelText("Ligne").value).toBe("3")
  })

  it("lists each instance with its cell and hit points, moves it with the arrow keys", async () => {
    global.fetch = vi.fn(async () => ({ ok: true, status: 200, json: async () => ({ creature_token: { ...token, x: 3 } }) }))
    mount()
    expect(screen.getByText("Blessé")).toBeTruthy()
    await act(async () => fireEvent.keyDown(screen.getByRole("button", { name: "Goule 1 : colonne 3, ligne 2" }), { key: "ArrowRight" }))
    expect(fetch.mock.calls[0][0]).toBe("/parties/7/creature_tokens/9")
    expect(body()).toEqual({ x: 3, y: 1 })
  })

  it("removes an instance", async () => {
    global.fetch = vi.fn(async () => ({ ok: true, status: 204, json: async () => ({}) }))
    const { onRemoved } = mount()
    await act(async () => fireEvent.click(screen.getByRole("button", { name: "Retirer Goule 1 de la carte" })))
    expect(fetch.mock.calls[0][1].method).toBe("DELETE")
    expect(onRemoved).toHaveBeenCalledWith(9)
  })

  it("writes the refusal of the server (occupied cell)", async () => {
    global.fetch = vi.fn(async () => ({ ok: false, status: 422, json: async () => ({ errors: ["Cette case est occupée."] }) }))
    const { onError } = mount()
    fireEvent.change(screen.getByLabelText("Colonne"), { target: { value: "1" } })
    fireEvent.change(screen.getByLabelText("Ligne"), { target: { value: "1" } })
    await act(async () => fireEvent.click(screen.getByRole("button", { name: "Poser sur la carte" })))
    expect(onError).toHaveBeenLastCalledWith("Cette case est occupée.")
  })

  it("says when the bestiary is empty", () => {
    mount({ creatures: [] })
    expect(screen.getByText(labels.empty_bestiary)).toBeTruthy()
  })
})

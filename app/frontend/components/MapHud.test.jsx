// Developer tests of the table HUD (panels of glass over the map). The map
// contract itself stays covered by MapIsland.test.jsx.
import { act, fireEvent, render, screen, within } from "@testing-library/react"
import { afterEach, describe, expect, it, vi } from "vitest"
import MapIsland from "./MapIsland"

vi.mock("@rails/actioncable", () => ({
  createConsumer: () => ({ subscriptions: { create: () => ({ perform() {}, send() {}, unsubscribe() {} }) }, send() {}, disconnect() {} }),
}))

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
    vision_unavailable: "Le brouillard de guerre n'est pas encore calculé par le serveur.",
    actions: "Actions",
    selection_title: "Pions",
    selection_empty: "Aucun pion sur la carte.",
    zoom: "Zoom de la carte",
    zoom_in: "Agrandir la carte",
    zoom_out: "Réduire la carte",
    zoom_level: "%{percent} %",
  },
}

const MAP = { width: 4, height: 3, cells: Array.from({ length: 3 }, () => Array(4).fill("empty")) }

function mount({ role = "gm", tokens = [{ id: 1, x: 0, y: 0, label: "Aldric" }] } = {}) {
  let handlers = {}
  const createCable = () => ({
    subscriptions: { create: (_id, callbacks) => ((handlers = callbacks), { perform() {}, send() {}, unsubscribe() {} }) },
    send() {},
    disconnect() {},
  })
  const view = render(<MapIsland partyId={7} role={role} labels={labels} createCable={createCable} mapPublished={false} />)
  act(() => handlers.connected?.())
  act(() => handlers.received({ event: "initial_state", map: MAP, tokens }))
  return view
}

afterEach(() => vi.restoreAllMocks())

describe("MapIsland HUD", () => {
  it("shows the mode with Exploration chosen and Combat switched off, its reason written next to it", () => {
    mount()
    const panel = screen.getByRole("region", { name: "Partie" })
    expect(within(panel).getByRole("button", { name: "Exploration" }).getAttribute("aria-pressed")).toBe("true")
    expect(within(panel).getByRole("button", { name: "Combat" }).disabled).toBe(true)
    expect(within(panel).getByText(labels.hud.combat_unavailable)).toBeTruthy()
  })

  it("says honestly that the fog is not served, without inventing a figure", () => {
    mount()
    expect(screen.getByText(labels.hud.vision_unavailable)).toBeTruthy()
  })

  it("offers the publication to the game master only", () => {
    const { unmount } = mount({ role: "gm" })
    expect(screen.getByText("Non publiée")).toBeTruthy()
    unmount()
    mount({ role: "player" })
    expect(screen.queryByText("Non publiée")).toBeNull()
    expect(screen.queryByRole("button", { name: "Publier aux joueurs" })).toBeNull()
  })

  it("lists the pawns in a titled panel with their count, and says so when there is none", () => {
    const { unmount } = mount()
    const panel = screen.getByRole("region", { name: /Pions/ })
    expect(within(panel).getByRole("list", { name: labels.token_list })).toBeTruthy()
    unmount()
    mount({ tokens: [] })
    expect(screen.getByText(labels.hud.selection_empty)).toBeTruthy()
  })

  it("lists every kind of cell of the legend with its word", () => {
    mount()
    const legend = screen.getByRole("region", { name: "Légende" })
    for (const word of ["Terrain", "Mur", "Ville", "Bâtiment", "Point de départ"]) {
      expect(within(legend).getByText(word)).toBeTruthy()
    }
  })

  it("zooms the view in and out with named buttons, within the steps", () => {
    mount()
    const zoomIn = screen.getByRole("button", { name: labels.hud.zoom_in })
    const zoomOut = screen.getByRole("button", { name: labels.hud.zoom_out })
    expect(screen.getByText("100 %")).toBeTruthy()
    fireEvent.click(zoomIn)
    expect(screen.getByText("150 %")).toBeTruthy()
    fireEvent.click(zoomIn)
    expect(screen.getByText("200 %")).toBeTruthy()
    expect(zoomIn.disabled).toBe(true)
    fireEvent.click(zoomOut)
    fireEvent.click(zoomOut)
    fireEvent.click(zoomOut)
    fireEvent.click(zoomOut)
    expect(screen.getByText("50 %")).toBeTruthy()
    expect(zoomOut.disabled).toBe(true)
  })
})

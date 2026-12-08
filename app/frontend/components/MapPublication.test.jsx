// Acceptance (Trello YcQr9wZu "Écran : bouton « Publier aux joueurs » de la
// carte du MJ et statut « non publiée » visible"), island side. The page side
// (props handed by the server) is spec/requests/map_tab/map_publish_button_spec.rb.
//
// Contract asked of the developer, on top of the one of the map island
// (MapIsland.test.jsx, Trello PWjNILfU). The ticket leaves the names free, the
// tests need fixed ones:
// - MapIsland receives a `mapPublished` prop (boolean) for the game master
//   only; a player's island receives none and never shows any publication
//   state nor control;
// - texts under `labels.publication`: `action`, `consequence`, `unpublished`,
//   `published` (config/locales/fr.yml);
// - game master with a map and mapPublished false: a status badge (design
//   system StatusBadge, class `ds-status-badge`) whose text is
//   labels.publication.unpublished, a real <button> (design system primary
//   button, classes `ds-button ds-button--primary`) named
//   labels.publication.action, and labels.publication.consequence written
//   next to it before any click (same parent element as the button, or
//   referenced by its aria-describedby). No inline style on them;
// - a click sends `fetch("/parties/<partyId>/map/publish", { method: "POST",
//   headers: { "X-CSRF-Token": <meta csrf-token read at this very call>,
//   Accept: "application/json" } })`; the token is never kept. On a 2xx
//   answer the badge reads labels.publication.published and the button is
//   gone. Publishing twice is harmless (the server answers 2xx again):
//   a double submission shows no error;
// - game master with mapPublished true: the badge reads
//   labels.publication.published, no button.
import { act, fireEvent, render, screen, within } from "@testing-library/react"
import Konva from "konva"
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest"
import MapIsland from "./MapIsland"

const PARTY_ID = 42
const PUBLISH_URL = `/parties/${PARTY_ID}/map/publish`

const labels = {
  region: "Carte de la partie",
  token_list: "Pions sur la carte",
  token_cell: "%{label} : colonne %{x}, ligne %{y}",
  move_refused: "Déplacement refusé.",
  empty: "Aucune carte n'est affichée pour le moment.",
  publication: {
    action: "Publier aux joueurs",
    consequence: "La carte deviendra visible des joueurs.",
    unpublished: "Non publiée",
    published: "Publiée",
  },
}

// Any publication word on screen ("publier" alone excluded, it is a verb of the button).
const PUBLICATION_WORDS = /publiée?(?![a-zà-ÿ])|publier aux joueurs/i

function mapOf() {
  const cells = Array.from({ length: 15 }, () => Array.from({ length: 20 }, () => "empty"))
  cells[0][3] = "wall"
  cells[7][10] = "city"
  return { width: 20, height: 15, cells, start_points: [[1, 1]] }
}

const GM_TOKENS = [{ id: 900001, x: 0, y: 2, label: "Aldric" }]
const TABLE_TOKENS = [{ id: 900001, x: 0, y: 2, label: "Aldric", mine: true }]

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

// Mounts the island; +props+ are the extra props handed by the page.
function mountIsland({ role, map, tokens, props = {} }) {
  const cable = fakeCable()
  const view = render(
    <MapIsland partyId={PARTY_ID} role={role} labels={labels} createCable={cable.createCable} {...props} />,
  )
  act(() => cable.handlers.connected?.())
  const state = map ? { event: "initial_state", map, tokens } : { event: "initial_state", map: null }
  act(() => cable.handlers.received(state))
  return { ...cable, ...view }
}

const mountGm = (mapPublished) =>
  mountIsland({ role: "gm", map: mapOf(), tokens: GM_TOKENS, props: { mapPublished } })

const publishButton = () => screen.queryByRole("button", { name: labels.publication.action })

function requirePublishButton() {
  const button = publishButton()
  expect(button, "no « Publier aux joueurs » button").toBeTruthy()
  return button
}

function badge() {
  const element = screen.queryByText(new RegExp(`^${labels.publication.unpublished}$|^${labels.publication.published}$`))
  expect(element, "no publication badge").toBeTruthy()
  return element
}

function gridNodes() {
  const stages = Konva.stages
  if (stages.length === 0) return []
  return stages[stages.length - 1].find(".grid")
}

const publishCalls = () => fetch.mock.calls.filter(([url]) => String(url) === PUBLISH_URL)

beforeEach(() => {
  setCsrfMeta("csrf-token-1")
  global.fetch = vi.fn(async () => jsonResponse(200, { published_at: "2026-11-22T09:00:00Z" }))
})

afterEach(() => {
  vi.restoreAllMocks()
  delete global.fetch
})

describe("criterion 1: Étant donné une carte non publiée / Quand un joueur de la table ouvre l'onglet Carte / Alors il ne voit ni bouton « Publier aux joueurs », ni badge de publication, ni aucune case de la carte, mais l'état vide explicite", () => {
  it("shows the player the explicit empty state of config/locales/fr.yml, no grid and no cell", () => {
    mountIsland({ role: "player", map: null })

    expect(screen.getByText(labels.empty)).toBeTruthy()
    expect(gridNodes()).toHaveLength(0)
  })

  it("shows the player no publication button nor badge", () => {
    const { container } = mountIsland({ role: "player", map: null })

    expect(publishButton()).toBeNull()
    expect(container.textContent).not.toMatch(PUBLICATION_WORDS)
  })

  it("shows no publication control to a player even when the page forges mapPublished", () => {
    const { container } = mountIsland({ role: "player", map: null, props: { mapPublished: false } })

    expect(publishButton()).toBeNull()
    expect(container.textContent).not.toMatch(PUBLICATION_WORDS)
  })
})

describe("criterion 2: Étant donné une carte non publiée / Quand le MJ ouvre la vue MJ de la carte / Alors le badge « Non publiée » et le bouton « Publier aux joueurs » sont affichés, avec la conséquence écrite à côté du bouton avant tout clic", () => {
  it("shows the « Non publiée » badge", () => {
    mountGm(false)

    expect(badge().textContent).toBe(labels.publication.unpublished)
  })

  it("shows the « Publier aux joueurs » button", () => {
    mountGm(false)

    expect(publishButton()).toBeTruthy()
  })

  it("writes the consequence next to the button before any click", () => {
    mountGm(false)
    const button = requirePublishButton()
    expect(button).toBeTruthy()

    const consequence = screen.getByText(labels.publication.consequence)
    const describedBy = (button.getAttribute("aria-describedby") || "").split(/\s+/).filter(Boolean)
    const referenced = describedBy.some((id) => document.getElementById(id)?.contains(consequence))
    const sameParent = button.parentElement.contains(consequence)
    expect(referenced || sameParent, "the consequence is neither referenced by the button nor next to it").toBe(true)
    expect(fetch).not.toHaveBeenCalled()
  })
})

describe("criterion 3: Étant donné le MJ sur sa carte non publiée / Quand il clique sur « Publier aux joueurs » / Alors une requête HTTP avec jeton CSRF appelle l'action de publication, le badge passe à « Publiée », le bouton disparaît, et un nouveau clic simulé (double soumission) ne produit aucune erreur visible", () => {
  it("POSTs to the publication action with the CSRF token of the page read at the click", async () => {
    mountGm(false)
    setCsrfMeta("csrf-token-at-click")

    await act(async () => {
      fireEvent.click(requirePublishButton())
    })

    expect(publishCalls()).toHaveLength(1)
    const [, options] = publishCalls()[0]
    expect(options.method).toBe("POST")
    const headers = new Headers(options.headers)
    expect(headers.get("X-CSRF-Token")).toBe("csrf-token-at-click")
    expect(headers.get("Accept")).toMatch(/application\/json/)
  })

  it("never sends anything on the WebSocket to publish", async () => {
    const { subscription, consumer } = mountGm(false)

    await act(async () => {
      fireEvent.click(requirePublishButton())
    })

    expect(subscription.perform).not.toHaveBeenCalled()
    expect(subscription.send).not.toHaveBeenCalled()
    expect(consumer.send).not.toHaveBeenCalled()
  })

  it("turns the badge to « Publiée » and removes the button once the server accepted", async () => {
    mountGm(false)

    await act(async () => {
      fireEvent.click(requirePublishButton())
    })

    expect(badge().textContent).toBe(labels.publication.published)
    expect(publishButton()).toBeNull()
  })

  it("keeps the badge « Non publiée » and the button while the server has not answered", async () => {
    let answer
    fetch.mockImplementation(() => new Promise((resolve) => (answer = resolve)))
    mountGm(false)

    await act(async () => {
      fireEvent.click(requirePublishButton())
    })
    expect(screen.queryByText(labels.publication.published)).toBeNull()

    await act(async () => answer(jsonResponse(200, { published_at: "2026-11-22T09:00:00Z" })))
    expect(badge().textContent).toBe(labels.publication.published)
  })

  it("shows no error on a double submission (two clicks before the answer)", async () => {
    const answers = []
    fetch.mockImplementation(() => new Promise((resolve) => answers.push(resolve)))
    mountGm(false)
    const button = requirePublishButton()

    await act(async () => {
      fireEvent.click(button)
      fireEvent.click(button)
    })
    await act(async () => {
      answers.forEach((resolve) => resolve(jsonResponse(200, { published_at: "2026-11-22T09:00:00Z" })))
    })

    expect(fetch.mock.calls.every(([url]) => String(url) === PUBLISH_URL)).toBe(true)
    expect(publishCalls().length).toBeGreaterThanOrEqual(1)
    expect(publishCalls().length).toBeLessThanOrEqual(2)
    expect(screen.queryByRole("alert")).toBeNull()
    expect(badge().textContent).toBe(labels.publication.published)
    expect(publishButton()).toBeNull()
  })

  it("shows the badge « Publiée » and no button when the page says the map is already published", () => {
    mountGm(true)

    expect(badge().textContent).toBe(labels.publication.published)
    expect(publishButton()).toBeNull()
  })
})

describe("criterion 4: Étant donné une carte publiée / Quand un joueur de la table ouvre l'onglet Carte / Alors la grille s'affiche (état filtré par le serveur), sans badge ni bouton de publication", () => {
  it("draws the grid sent by the server for the player, without badge nor button", () => {
    const { container } = mountIsland({ role: "player", map: mapOf(), tokens: TABLE_TOKENS })

    expect(gridNodes()).toHaveLength(1)
    expect(publishButton()).toBeNull()
    expect(container.textContent).not.toMatch(PUBLICATION_WORDS)
  })

  it("draws the grid when the publication reaches an open player tab, still without badge nor button", () => {
    const { handlers, container } = mountIsland({ role: "player", map: null })

    act(() => handlers.received({ event: "map_published", map: mapOf() }))

    expect(gridNodes()).toHaveLength(1)
    expect(publishButton()).toBeNull()
    expect(container.textContent).not.toMatch(PUBLICATION_WORDS)
  })
})

describe("criterion 5: Étant donné la vue MJ rendue / Quand on l'inspecte / Alors composants et tokens du design system uniquement (badge d'état, bouton primaire, aucun style en ligne), bouton <button> réel, état du badge non porté par la seule couleur", () => {
  it("renders the action as a real <button> of the design system primary variant, without inline style", () => {
    mountGm(false)
    const button = requirePublishButton()

    expect(button.tagName).toBe("BUTTON")
    expect(button.getAttribute("type")).toBe("button")
    expect(button.classList.contains("ds-button")).toBe(true)
    expect(button.classList.contains("ds-button--primary")).toBe(true)
    expect(button.hasAttribute("style")).toBe(false)
  })

  it("renders the state with the design system status badge, written in words, without inline style", () => {
    mountGm(false)
    const element = badge()
    const host = element.closest(".ds-status-badge")

    expect(host, "the badge is not a ds-status-badge").toBeTruthy()
    expect(host.hasAttribute("style")).toBe(false)
    expect(within(host).getByText(labels.publication.unpublished)).toBeTruthy()
  })
})

// Acceptance (Trello 6o9QL8xs "Écran : bloc « Mode TV » de l'onglet Partie"),
// island side. The page side (props handed by the server, absence for a
// player, 404 for a stranger) is
// spec/requests/party_tab/gm_party_tab_tv_mode_spec.rb.
//
// Contract asked of the developer (the ticket leaves the names free, the tests
// need fixed ones):
// - default export of app/frontend/components/TvModeBlock.jsx, registered in
//   app/frontend/islands.jsx under `data-island="tv-mode"`; props `partyId`,
//   `labels` (config/locales/fr.yml) and an optional `createCable` (same
//   injection as MapIsland: returns an Action Cable consumer);
// - on mount: `fetch("/parties/<partyId>/tv_link")` (GET) answering
//   `{ active: false }` or `{ active: true, expires_at }`;
// - mutations by fetch, each with the header `X-CSRF-Token` read from the
//   meta csrf-token of the page:
//     open        POST   /parties/<id>/tv_link            -> { url, expires_at }
//     regenerate  POST   /parties/<id>/tv_link/regenerate -> { url, expires_at }
//     extend      POST   /parties/<id>/tv_link/extend     -> { expires_at }
//     cut         DELETE /parties/<id>/tv_link            -> 204
// - real time: one subscription `{ channel: "TvChannel", party_id: <id> }`;
//   the message `{ event: "tv_ending_soon", extendable: true }` shows the
//   extension alert;
// - the deadline is rendered in a <time> element whose `dateTime` is the
//   instant answered by the server and whose text is the local date and time;
//   labels.expires is written next to it;
// - cut and regenerate ask an inline confirmation (labels.confirm_cut /
//   labels.confirm_regenerate) with two buttons labels.confirm and
//   labels.cancel; the action is sent only once confirmed;
// - buttons and links are design system buttons (`ds-button` plus a variant
//   `ds-button--primary|secondary|tertiary|danger`, which declares the 44 px
//   control size); copy confirmation, errors and the extension alert are in a
//   live region (aria-live, or role status / alert).
import { act, fireEvent, render, screen, waitFor, within } from "@testing-library/react"
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest"

const sharedCable = vi.hoisted(() => ({ consumer: null }))
vi.mock("@rails/actioncable", () => ({ createConsumer: () => sharedCable.consumer }))

import { mountIslands, unmountIslands } from "../islands"

const PARTY_ID = 42
const BASE = `/parties/${PARTY_ID}/tv_link`
const URL_1 = "https://wm84.test/tv/20261203-les-brumes-d-ys-Ab12Cd34Ef56Gh78Ij90Kl12Mn34Op56"
const URL_2 = "https://wm84.test/tv/20261203-les-brumes-d-ys-Zz98Yy76Xx54Ww32Vv10Uu98Tt76Ss54"
const EXPIRES_1 = "2026-12-04T05:37:00Z"
const EXPIRES_2 = "2026-12-04T09:14:00Z"
const EXTENDED = "2026-12-04T11:37:00Z"
const CSRF = "csrf-token-of-the-page"

const labels = {
  title: "Mode TV",
  open: "Ouvrir le mode TV",
  copy: "Copier le lien",
  copied: "Lien copié dans le presse-papiers.",
  open_screen: "Ouvrir l'écran TV",
  cut: "Couper le mode TV",
  regenerate: "Régénérer le lien",
  active: "Le mode TV est actif.",
  expires: "Fin prévue :",
  confirm_cut: "Couper le mode TV ? Le lien actuel cessera de fonctionner.",
  confirm_regenerate: "Régénérer le lien ? Le lien actuel cessera de fonctionner.",
  confirm: "Confirmer",
  cancel: "Annuler",
  error: "L'action n'a pas abouti. Réessayez.",
  ending_soon: "Le mode TV va prendre fin dans 1 h, voulez-vous le prolonger ?",
  extend_yes: "Oui",
  extend_no: "Non",
}

// ---------------------------------------------------------------- helpers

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
    json: async () => body,
    text: async () => (body === undefined ? "" : JSON.stringify(body)),
  }
}

// fetch stub answering by "METHOD path"; unknown routes answer 404.
function stubServer(routes) {
  const fetchMock = vi.fn(async (input, init = {}) => {
    const path = new URL(String(input), "http://localhost").pathname
    const method = (init.method || "GET").toUpperCase()
    const answer = routes[`${method} ${path}`]
    return answer ? answer() : jsonResponse(404, {})
  })
  vi.stubGlobal("fetch", fetchMock)
  return fetchMock
}

function callsTo(fetchMock, method, path) {
  return fetchMock.mock.calls.filter(([input, init = {}]) => {
    const target = new URL(String(input), "http://localhost").pathname
    return target === path && (init.method || "GET").toUpperCase() === method
  })
}

function csrfOf(call) {
  return new Headers(call[1]?.headers || {}).get("X-CSRF-Token")
}

function inactive() {
  return { [`GET ${BASE}`]: () => jsonResponse(200, { active: false }) }
}

function activeAfterReload() {
  return { [`GET ${BASE}`]: () => jsonResponse(200, { active: true, expires_at: EXPIRES_1 }) }
}

function mutations(overrides = {}) {
  return {
    [`POST ${BASE}`]: () => jsonResponse(201, { url: URL_1, expires_at: EXPIRES_1 }),
    [`POST ${BASE}/regenerate`]: () => jsonResponse(200, { url: URL_2, expires_at: EXPIRES_2 }),
    [`POST ${BASE}/extend`]: () => jsonResponse(200, { expires_at: EXTENDED }),
    [`DELETE ${BASE}`]: () => jsonResponse(204, undefined),
    ...overrides,
  }
}

// The component under test, loaded lazily so that its absence fails each
// example with a clear message instead of breaking the whole file.
const blockModules = import.meta.glob("./TvModeBlock.jsx")

async function loadBlock() {
  const loader = blockModules["./TvModeBlock.jsx"]
  if (!loader) throw new Error("app/frontend/components/TvModeBlock.jsx is missing (feature absent)")
  return (await loader()).default
}

async function renderBlock(cable = fakeCable()) {
  const TvModeBlock = await loadBlock()
  const view = render(<TvModeBlock partyId={PARTY_ID} labels={labels} createCable={cable.createCable} />)
  return { ...view, cable }
}

async function click(element) {
  await act(async () => {
    fireEvent.click(element)
  })
}

// Opens a link from the "no link" state: the block is then in the "just opened" state.
async function renderJustOpened(overrides = {}) {
  const fetchMock = stubServer({ ...inactive(), ...mutations(overrides) })
  const view = await renderBlock()
  await click(await screen.findByRole("button", { name: labels.open }))
  await screen.findByRole("button", { name: labels.copy })
  return { ...view, fetchMock }
}

async function renderActiveAfterReload(overrides = {}) {
  const fetchMock = stubServer({ ...activeAfterReload(), ...mutations(overrides) })
  const view = await renderBlock()
  await screen.findByText(labels.active)
  return { ...view, fetchMock }
}

// Local date and time of an ISO instant, as a pattern on the rendered text.
function localDateTimePattern(iso) {
  const date = new Date(iso)
  const minutes = String(date.getMinutes()).padStart(2, "0")
  return { hour: new RegExp(`(^|\\D)0?${date.getHours()}\\s*(:|h)\\s*${minutes}`), day: new RegExp(`(^|\\D)0?${date.getDate()}(\\D|$)`) }
}

function deadlineElements(container) {
  return Array.from(container.querySelectorAll("time[datetime]"))
}

function expectDeadline(container, iso) {
  const times = deadlineElements(container).filter((node) => new Date(node.getAttribute("datetime")).getTime() === new Date(iso).getTime())
  expect(times, `no <time> for ${iso}`).toHaveLength(1)
  const { hour, day } = localDateTimePattern(iso)
  expect(times[0].textContent).toMatch(hour)
  expect(times[0].textContent).toMatch(day)
  expect(container.textContent).toContain(labels.expires)
}

function isAnnounced(element) {
  for (let node = element; node; node = node.parentElement) {
    const live = node.getAttribute?.("aria-live")
    const role = node.getAttribute?.("role")
    if (live === "polite" || live === "assertive" || ["status", "alert", "log"].includes(role)) return true
  }
  return false
}

function accessibleName(node) {
  const labelledby = node.getAttribute("aria-labelledby")
  if (labelledby) return labelledby.split(/\s+/).map((id) => document.getElementById(id)?.textContent || "").join(" ").trim()
  return (node.getAttribute("aria-label") || node.textContent || node.getAttribute("title") || "").trim()
}

function controls(container) {
  return Array.from(container.querySelectorAll("button, a[href], input, select, textarea"))
}

function expectNoPairing(container) {
  expect(container.textContent).not.toMatch(/appairage|code/i)
  const editable = Array.from(container.querySelectorAll("input, textarea, select")).filter((node) => !node.readOnly)
  expect(editable).toHaveLength(0)
}

function expectNoExtensionButtonOutsideAlert(container) {
  const names = controls(container).map(accessibleName)
  names.forEach((name) => expect(name).not.toMatch(/prolong|\+\s*6/i))
  expect(screen.queryByRole("button", { name: labels.extend_yes })).toBeNull()
}

// Design system and texts: no inline style, design system buttons with a
// name, and no text that is neither a label, the link nor a deadline.
function expectDesignSystemConformity(container, extraTexts = []) {
  expect(container.querySelectorAll("[style]")).toHaveLength(0)
  controls(container).forEach((node) => {
    expect(node.className, node.outerHTML).toMatch(/(^|\s)ds-button(\s|$)/)
    expect(node.className, node.outerHTML).toMatch(/(^|\s)ds-button--(primary|secondary|tertiary|danger)(\s|$)/)
    expect(accessibleName(node), node.outerHTML).not.toBe("")
  })
  let rest = container.textContent
  deadlineElements(container).forEach((node) => {
    rest = rest.replace(node.textContent, " ")
  })
  ;[...Object.values(labels), ...extraTexts]
    .sort((a, b) => b.length - a.length)
    .forEach((text) => {
      rest = rest.split(text).join(" ")
    })
  expect(rest, `hard-coded text: ${rest.trim()}`).toMatch(/^[\s:·,.–—()]*$/)
}

beforeEach(() => {
  setCsrfMeta(CSRF)
})

afterEach(() => {
  vi.unstubAllGlobals()
  vi.restoreAllMocks()
})

// ---------------------------------------------------------------- criteria

describe("criterion 2: Étant donné le MJ d'une partie P sans lien actif / Quand il affiche l'onglet Partie, active « Ouvrir le mode TV », puis recharge la page / Alors après l'ouverture le bloc affiche le lien complet, son échéance en heure locale et les quatre boutons ; après rechargement, mode TV actif avec son échéance (GET …/tv_link) sans lien ni secret ; aucun code court", () => {
  it("reads the state by GET /parties/:party_id/tv_link on mount and offers « Ouvrir le mode TV » without a link", async () => {
    const fetchMock = stubServer({ ...inactive(), ...mutations() })
    const { container } = await renderBlock()

    await screen.findByRole("button", { name: labels.open })

    expect(callsTo(fetchMock, "GET", BASE)).toHaveLength(1)
    expect(screen.queryByRole("button", { name: labels.copy })).toBeNull()
    expect(screen.queryByRole("button", { name: labels.cut })).toBeNull()
    expect(container.textContent).not.toMatch(/\/tv\//)
  })

  it("opens the link by POST with the CSRF token of the page", async () => {
    const { fetchMock } = await renderJustOpened()

    const posts = callsTo(fetchMock, "POST", BASE)
    expect(posts).toHaveLength(1)
    expect(csrfOf(posts[0])).toBe(CSRF)
  })

  it("shows, just after opening, the full link, its local deadline and the four buttons", async () => {
    const { container } = await renderJustOpened()

    expect(container.textContent).toContain(URL_1)
    expectDeadline(container, EXPIRES_1)
    expect(screen.getByRole("button", { name: labels.copy })).toBeTruthy()
    expect(screen.getByRole("button", { name: labels.cut })).toBeTruthy()
    expect(screen.getByRole("button", { name: labels.regenerate })).toBeTruthy()
    const screenLink = screen.getByRole("link", { name: labels.open_screen })
    expect(screenLink.getAttribute("href")).toBe(URL_1)
    expect(screenLink.getAttribute("target")).toBe("_blank")
    expect(screenLink.getAttribute("rel") || "").toMatch(/noopener/)
    expect(screen.queryByRole("button", { name: labels.open })).toBeNull()
  })

  it("shows, after reloading with an active link, « actif » and the deadline read from the server, with cut and regenerate", async () => {
    const { container } = await renderActiveAfterReload()

    expectDeadline(container, EXPIRES_1)
    expect(screen.getByRole("button", { name: labels.cut })).toBeTruthy()
    expect(screen.getByRole("button", { name: labels.regenerate })).toBeTruthy()
    expect(screen.queryByRole("button", { name: labels.open })).toBeNull()
  })

  it("never shows a link nor a secret after reloading: no URL, no copy button, no screen link", async () => {
    const { container } = await renderActiveAfterReload()

    expect(container.textContent).not.toMatch(/\/tv\/|https?:/)
    expect(container.querySelector("a[href*='/tv/']")).toBeNull()
    expect(screen.queryByRole("button", { name: labels.copy })).toBeNull()
    expect(screen.queryByRole("link", { name: labels.open_screen })).toBeNull()
  })

  it("gives a new copiable link when « Régénérer le lien » is confirmed after reloading", async () => {
    const { container } = await renderActiveAfterReload()

    await click(screen.getByRole("button", { name: labels.regenerate }))
    await click(screen.getByRole("button", { name: labels.confirm }))

    await screen.findByRole("button", { name: labels.copy })
    expect(container.textContent).toContain(URL_2)
  })

  it("shows no short code nor pairing field in any state", async () => {
    const reloaded = await renderActiveAfterReload()
    expectNoPairing(reloaded.container)
    reloaded.unmount()

    const opened = await renderJustOpened()
    expectNoPairing(opened.container)
  })
})

describe("criterion 3: Étant donné le MJ avec un lien actif / Quand il active « Copier le lien » (presse-papiers simulé) / Alors le lien complet est copié, un message de confirmation issu de fr.yml s'affiche et est annoncé (région live), et le focus reste sur le bouton", () => {
  it("copies the full link, announces labels.copied and keeps the focus on the button", async () => {
    const writeText = vi.fn().mockResolvedValue(undefined)
    Object.defineProperty(navigator, "clipboard", { value: { writeText }, configurable: true })
    await renderJustOpened()
    const button = screen.getByRole("button", { name: labels.copy })
    button.focus()

    await click(button)

    expect(writeText).toHaveBeenCalledWith(URL_1)
    const message = await screen.findByText(labels.copied)
    expect(isAnnounced(message)).toBe(true)
    expect(document.activeElement).toBe(button)
  })
})

describe("criterion 4: Étant donné le MJ avec un lien actif / Quand il active « Couper le mode TV », puis « Régénérer le lien », et annule la confirmation puis la valide / Alors confirmation avant chaque action, annuler ne modifie rien, valider appelle le serveur ; nouveau lien après régénération ; état sans lien après coupure ; erreur affichée et annoncée", () => {
  it("asks a confirmation before cutting, and cancelling it sends nothing and changes nothing", async () => {
    const { container, fetchMock } = await renderJustOpened()

    await click(screen.getByRole("button", { name: labels.cut }))
    expect(screen.getByText(labels.confirm_cut)).toBeTruthy()
    expect(callsTo(fetchMock, "DELETE", BASE)).toHaveLength(0)

    await click(screen.getByRole("button", { name: labels.cancel }))

    expect(screen.queryByText(labels.confirm_cut)).toBeNull()
    expect(callsTo(fetchMock, "DELETE", BASE)).toHaveLength(0)
    expect(container.textContent).toContain(URL_1)
    expect(screen.getByRole("button", { name: labels.cut })).toBeTruthy()
  })

  it("cuts by DELETE with the CSRF token once confirmed, then comes back to the state without link", async () => {
    const { container, fetchMock } = await renderJustOpened()

    await click(screen.getByRole("button", { name: labels.cut }))
    await click(screen.getByRole("button", { name: labels.confirm }))

    const deletes = callsTo(fetchMock, "DELETE", BASE)
    expect(deletes).toHaveLength(1)
    expect(csrfOf(deletes[0])).toBe(CSRF)
    await screen.findByRole("button", { name: labels.open })
    expect(container.textContent).not.toContain(URL_1)
    expect(deadlineElements(container)).toHaveLength(0)
    expect(screen.queryByRole("button", { name: labels.cut })).toBeNull()
  })

  it("asks a confirmation before regenerating, and cancelling it sends nothing and keeps the current link", async () => {
    const { container, fetchMock } = await renderJustOpened()

    await click(screen.getByRole("button", { name: labels.regenerate }))
    expect(screen.getByText(labels.confirm_regenerate)).toBeTruthy()
    expect(callsTo(fetchMock, "POST", `${BASE}/regenerate`)).toHaveLength(0)

    await click(screen.getByRole("button", { name: labels.cancel }))

    expect(screen.queryByText(labels.confirm_regenerate)).toBeNull()
    expect(callsTo(fetchMock, "POST", `${BASE}/regenerate`)).toHaveLength(0)
    expect(container.textContent).toContain(URL_1)
  })

  it("regenerates by POST with the CSRF token once confirmed, then shows the new link and no longer the old one", async () => {
    const { container, fetchMock } = await renderJustOpened()

    await click(screen.getByRole("button", { name: labels.regenerate }))
    await click(screen.getByRole("button", { name: labels.confirm }))

    const posts = callsTo(fetchMock, "POST", `${BASE}/regenerate`)
    expect(posts).toHaveLength(1)
    expect(csrfOf(posts[0])).toBe(CSRF)
    await waitFor(() => expect(container.textContent).toContain(URL_2))
    expect(container.textContent).not.toContain(URL_1)
    expect(screen.getByRole("link", { name: labels.open_screen }).getAttribute("href")).toBe(URL_2)
    expectDeadline(container, EXPIRES_2)
  })

  it("shows and announces labels.error when the server refuses the regeneration", async () => {
    await renderJustOpened({ [`POST ${BASE}/regenerate`]: () => jsonResponse(500, {}) })

    await click(screen.getByRole("button", { name: labels.regenerate }))
    await click(screen.getByRole("button", { name: labels.confirm }))

    const message = await screen.findByText(labels.error)
    expect(isAnnounced(message)).toBe(true)
  })

  it("shows and announces labels.error when the server refuses the cut, and keeps the link", async () => {
    const { container } = await renderJustOpened({ [`DELETE ${BASE}`]: () => jsonResponse(422, {}) })

    await click(screen.getByRole("button", { name: labels.cut }))
    await click(screen.getByRole("button", { name: labels.confirm }))

    const message = await screen.findByText(labels.error)
    expect(isAnnounced(message)).toBe(true)
    expect(container.textContent).toContain(URL_1)
  })
})

describe("criterion 5: Étant donné le MJ connecté avec un lien actif, à qui le serveur signale « fin du mode TV dans 1 h » / Quand l'alerte s'affiche puis « Oui », ou « Non » / Alors l'alerte est annoncée sans piéger le focus ; « Oui » prolonge (+6 h) et affiche la nouvelle échéance, « Non » n'envoie rien et l'alerte disparaît ; aucun autre bouton de prolongation", () => {
  async function signalEndingSoon(cable, message = { event: "tv_ending_soon", extendable: true }) {
    await act(async () => {
      cable.handlers.received(message)
    })
  }

  it("subscribes to the TvChannel of the party", async () => {
    const { cable } = await renderActiveAfterReload()

    expect(cable.consumer.subscriptions.create).toHaveBeenCalledWith(
      expect.objectContaining({ channel: "TvChannel", party_id: PARTY_ID }),
      expect.any(Object),
    )
  })

  it("announces the alert without moving nor trapping the focus", async () => {
    const { cable, container } = await renderActiveAfterReload()
    const before = screen.getByRole("button", { name: labels.regenerate })
    before.focus()

    await signalEndingSoon(cable)

    const alert = await screen.findByText(labels.ending_soon)
    expect(isAnnounced(alert)).toBe(true)
    expect(document.activeElement).toBe(before)
    expect(container.querySelector('[aria-modal="true"]')).toBeNull()
    expect(screen.getByRole("button", { name: labels.extend_yes })).toBeTruthy()
    expect(screen.getByRole("button", { name: labels.extend_no })).toBeTruthy()
  })

  it("« Oui » sends the extension by POST with the CSRF token, shows the new deadline and the alert disappears", async () => {
    const { cable, container, fetchMock } = await renderActiveAfterReload()
    await signalEndingSoon(cable)

    await click(await screen.findByRole("button", { name: labels.extend_yes }))

    const posts = callsTo(fetchMock, "POST", `${BASE}/extend`)
    expect(posts).toHaveLength(1)
    expect(csrfOf(posts[0])).toBe(CSRF)
    await waitFor(() => expect(screen.queryByText(labels.ending_soon)).toBeNull())
    expectDeadline(container, EXTENDED)
  })

  it("« Non » sends nothing, keeps the deadline and the alert disappears", async () => {
    const { cable, container, fetchMock } = await renderActiveAfterReload()
    await signalEndingSoon(cable)

    await click(await screen.findByRole("button", { name: labels.extend_no }))

    expect(callsTo(fetchMock, "POST", `${BASE}/extend`)).toHaveLength(0)
    expect(screen.queryByText(labels.ending_soon)).toBeNull()
    expectDeadline(container, EXPIRES_1)
  })

  it("ignores an end-of-mode message that is not extendable (the screen's message)", async () => {
    const { cable } = await renderActiveAfterReload()

    await signalEndingSoon(cable, { event: "tv_ending_soon" })

    expect(screen.queryByText(labels.ending_soon)).toBeNull()
  })

  it("offers no extension button outside the alert, in any state", async () => {
    const reloaded = await renderActiveAfterReload()
    expectNoExtensionButtonOutsideAlert(reloaded.container)
    reloaded.unmount()

    const opened = await renderJustOpened()
    expectNoExtensionButtonOutsideAlert(opened.container)
    opened.unmount()

    stubServer({ ...inactive(), ...mutations() })
    const { container } = await renderBlock()
    await screen.findByRole("button", { name: labels.open })
    expectNoExtensionButtonOutsideAlert(container)
  })

  it("closes its subscription when unmounted", async () => {
    const { cable, unmount } = await renderActiveAfterReload()

    unmount()

    expect(cable.subscription.unsubscribe).toHaveBeenCalled()
  })
})

describe("criterion 6: Étant donné le bloc « Mode TV » dans chacun de ses états / Quand on inspecte son rendu / Alors aucun style=, boutons du design system, nom accessible sur chaque contrôle, messages en région aria-live, cibles de 44 px déclarées, textes issus de fr.yml", () => {
  it("conforms without link", async () => {
    stubServer({ ...inactive(), ...mutations() })
    const { container } = await renderBlock()
    await screen.findByRole("button", { name: labels.open })

    expectDesignSystemConformity(container)
  })

  it("conforms just after opening", async () => {
    const { container } = await renderJustOpened()

    expectDesignSystemConformity(container, [URL_1])
  })

  it("conforms when active after reloading", async () => {
    const { container } = await renderActiveAfterReload()

    expectDesignSystemConformity(container)
  })

  it("conforms with the extension alert", async () => {
    const { cable, container } = await renderActiveAfterReload()
    await act(async () => {
      cable.handlers.received({ event: "tv_ending_soon", extendable: true })
    })
    await screen.findByText(labels.ending_soon)

    expectDesignSystemConformity(container)
  })

  it("conforms with a confirmation", async () => {
    const { container } = await renderJustOpened()
    await click(screen.getByRole("button", { name: labels.cut }))

    expectDesignSystemConformity(container, [URL_1])
  })

  it("conforms with an error, announced", async () => {
    const { container } = await renderJustOpened({ [`DELETE ${BASE}`]: () => jsonResponse(500, {}) })
    await click(screen.getByRole("button", { name: labels.cut }))
    await click(screen.getByRole("button", { name: labels.confirm }))
    const message = await screen.findByText(labels.error)

    expect(isAnnounced(message)).toBe(true)
    expectDesignSystemConformity(container, [URL_1])
  })

  it("conforms after copying, the confirmation being announced", async () => {
    Object.defineProperty(navigator, "clipboard", { value: { writeText: vi.fn().mockResolvedValue(undefined) }, configurable: true })
    const { container } = await renderJustOpened()
    await click(screen.getByRole("button", { name: labels.copy }))
    const message = await screen.findByText(labels.copied)

    expect(isAnnounced(message)).toBe(true)
    expectDesignSystemConformity(container, [URL_1])
  })
})

describe("the island registry", () => {
  afterEach(() => {
    act(() => unmountIslands())
    document.body.innerHTML = ""
  })

  it("mounts the TV mode block on data-island=\"tv-mode\" with the props handed by the page", async () => {
    sharedCable.consumer = fakeCable().consumer
    stubServer({ ...inactive(), ...mutations() })
    const props = JSON.stringify({ partyId: PARTY_ID, labels }).replace(/"/g, "&quot;")
    document.body.innerHTML = `<div data-island="tv-mode" data-island-props="${props}"></div>`

    await act(async () => mountIslands())

    const island = document.querySelector('[data-island="tv-mode"]')
    expect(await within(island).findByRole("button", { name: labels.open })).toBeTruthy()
  })
})

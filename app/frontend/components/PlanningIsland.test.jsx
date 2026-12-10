// Acceptance (ticket "Écran Planning : calendrier mensuel et séances à venir
// de toutes les tables du compte, réponse d'un joueur depuis l'application"),
// browser side. The page that mounts the island is covered by
// spec/requests/planning_screen/planning_page_spec.rb.
//
// Contract asked of the developer (the ticket leaves the names free, the tests
// need fixed ones):
// - default export of app/frontend/components/PlanningIsland.jsx, registered
//   as `planning` in the REGISTRY of app/frontend/islands.jsx. Props: `labels`
//   (flat object of texts of config/locales/fr.yml, keys used below; the
//   `count_*` labels carry `%{count}`);
// - data comes only from the server read: `GET /planning/sessions` (upcoming
//   sessions) and `GET /planning/sessions?month=YYYY-MM` (sessions of a month),
//   with no other query parameter. "Today" is `new Date()`; dates and times are
//   shown in the time zone of the browser;
// - calendar: the title of the displayed month is a heading holding the French
//   month name and the year ("Octobre 2026", case free); each day of the month
//   is an element `[data-date="YYYY-MM-DD"]` (local date); today's cell carries
//   `aria-current="date"` (on itself or a descendant); a day holding a session
//   names the role of the account on that table in its text or aria-label
//   (labels.role_gm / labels.role_player), not only through the pill colour;
//   "Mois précédent" / "Mois suivant" are native buttons named
//   labels.previous_month / labels.next_month;
// - upcoming list: each session is an element `[data-session-id="<id>"]` that
//   shows the time, the table name, the role, the counts (labels.count_*, with
//   %{count} replaced) and one `li` per member holding the pseudo and the
//   status label (labels.status_*), readable by a screen reader (not inside
//   aria-hidden);
// - answer: only on a session where the account is a player and that has not
//   started, three buttons whose accessible name contains labels.answer_present
//   / answer_maybe / answer_absent, with `aria-pressed`. A click sends
//   `PUT` (or `PATCH`) `/parties/<party.id>/game_sessions/<id>/attendance`,
//   JSON body `{ "attendance": { "status": "<status>" } }` and the header
//   `X-CSRF-Token` read from `meta[name="csrf-token"]`; on success the chosen
//   button is pressed and labels.answer_saved is announced in a region with
//   `role="status"` or `aria-live`;
// - empty state: labels.empty in the upcoming list, the calendar stays shown.
import { act, cleanup, fireEvent, render, screen, waitFor, within } from "@testing-library/react"
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest"
import PlanningIsland from "./PlanningIsland"

const labels = {
  previous_month: "Mois précédent",
  next_month: "Mois suivant",
  role_gm: "Vous menez",
  role_player: "Vous jouez",
  answer_present: "Je serai là",
  answer_maybe: "Peut-être",
  answer_absent: "Absent",
  answer_saved: "Réponse enregistrée",
  status_present: "Présent",
  status_maybe: "Peut-être",
  status_absent: "Absent",
  status_no_response: "Sans réponse",
  count_present: "%{count} présents",
  count_maybe: "%{count} peut-être",
  count_absent: "%{count} absents",
  count_no_response: "%{count} sans réponse",
  empty: "Aucune séance à venir",
}

const CSRF = "csrf-token-of-the-page"
const ORIGINAL_TZ = process.env.TZ

// A session as served by GET /planning/sessions (allow-listed projection).
function session(id, startsAt, { party, role = "player", ownStatus = null, members = [] }) {
  const tally = (status) => members.filter((member) => member.status === status).length
  return {
    id,
    starts_at: startsAt,
    duration_minutes: 180,
    location: "online",
    location_details: null,
    message: null,
    party,
    role,
    own_status: ownStatus,
    counts: { present: tally("present"), maybe: tally("maybe"), absent: tally("absent"), no_response: tally(null) },
    members,
  }
}

function jsonResponse(body) {
  return { ok: true, status: 200, json: async () => body, text: async () => JSON.stringify(body) }
}

// Fake server: upcoming sessions without `month`, a month's sessions with it,
// and the recorded answer for a mutation.
function stubServer({ upcoming = [], months = {} } = {}) {
  const fetchMock = vi.fn(async (url, options = {}) => {
    const method = (options.method || "GET").toUpperCase()
    if (method !== "GET") return jsonResponse({ status: JSON.parse(options.body).attendance.status })

    const month = String(url).match(/month=(\d{4}-\d{2})/)
    return jsonResponse({ sessions: month ? months[month[1]] || [] : upcoming })
  })
  vi.stubGlobal("fetch", fetchMock)
  return fetchMock
}

function setClock(iso, timeZone = "Europe/Paris") {
  process.env.TZ = timeZone
  vi.useFakeTimers({ now: new Date(iso), toFake: ["Date"] })
}

// Text a screen reader reads in +element+: text outside aria-hidden plus aria-labels.
function accessibleText(element) {
  const clone = element.cloneNode(true)
  clone.querySelectorAll('[aria-hidden="true"]').forEach((node) => node.remove())
  const ariaLabels = [clone, ...clone.querySelectorAll("[aria-label]")].map((node) => node.getAttribute("aria-label") || "")
  return [clone.textContent, ...ariaLabels].join(" ")
}

async function sessionElement(id) {
  return waitFor(() => {
    const element = document.querySelector(`[data-session-id="${id}"]`)
    if (!element) throw new Error(`no [data-session-id="${id}"] element`)
    return element
  })
}

async function dayCell(date) {
  return waitFor(() => {
    const element = document.querySelector(`[data-date="${date}"]`)
    if (!element) throw new Error(`no [data-date="${date}"] cell`)
    return element
  })
}

// Smallest `li` of +container+ whose text holds +pseudo+.
function memberLine(container, pseudo) {
  const lines = [...container.querySelectorAll("li")].filter((line) => line.textContent.includes(pseudo))
  if (lines.length === 0) throw new Error(`no li for ${pseudo}`)
  return lines[lines.length - 1]
}

const nameIncludes = (text) => (name) => name.includes(text)
const answerButtons = (container, key) => within(container).queryAllByRole("button", { name: nameIncludes(labels[key]) })

beforeEach(() => {
  document.head.innerHTML = `<meta name="csrf-token" content="${CSRF}">`
})

afterEach(() => {
  cleanup()
  vi.useRealTimers()
  vi.unstubAllGlobals()
  vi.restoreAllMocks()
  process.env.TZ = ORIGINAL_TZ
  document.head.innerHTML = ""
})

const P1 = { id: 10, name: "Les Cendres de Valmorne" }
const P2 = { id: 20, name: "La Marche des Neuf Portes" }

describe("criterion 1: data comes only from the server read of the Planning", () => {
  it("reads the sessions from GET /planning/sessions only, with no party nor account identifier", async () => {
    setClock("2026-11-01T10:00:00Z")
    const fetchMock = stubServer({ upcoming: [session(202, "2026-11-14T19:00:00Z", { party: P2 })] })

    render(<PlanningIsland labels={labels} />)
    await sessionElement(202)

    const reads = fetchMock.mock.calls.filter(([, options = {}]) => (options.method || "GET").toUpperCase() === "GET")
    expect(reads.length).toBeGreaterThan(0)
    reads.forEach(([url]) => {
      expect(String(url)).toMatch(/^(https?:\/\/[^/]+)?\/planning\/sessions(\?month=\d{4}-\d{2})?$/)
    })
  })
})

describe("criterion 2: a player answers « peut-être » for himself on an upcoming session", () => {
  const members = [
    { pseudo: "Rhoswen", readable_id: "#RHO-0001", status: "present" },
    { pseudo: "Ambre", readable_id: "#AMB-0002", status: null },
    { pseudo: "Kaelen", readable_id: "#KAE-0003", status: null },
  ]
  const past = session(201, "2026-11-01T08:00:00Z", { party: P2, members })
  const led = session(101, "2026-11-10T19:00:00Z", { party: P1, role: "gm", ownStatus: "present", members })
  const upcoming = session(202, "2026-11-14T19:00:00Z", { party: P2, members })

  function renderPlanning() {
    setClock("2026-11-01T10:00:00Z")
    const fetchMock = stubServer({ upcoming: [led, upcoming], months: { "2026-11": [past, led, upcoming] } })
    render(<PlanningIsland labels={labels} />)
    return fetchMock
  }

  it("sends the answer « peut-être » of A to S2 by HTTP with the CSRF token, for A only", async () => {
    const fetchMock = renderPlanning()
    const s2 = await sessionElement(202)

    await act(async () => fireEvent.click(answerButtons(s2, "answer_maybe")[0]))

    await waitFor(() => {
      const mutation = fetchMock.mock.calls.find(([, options = {}]) => (options.method || "GET").toUpperCase() !== "GET")
      expect(mutation).toBeDefined()
      const [url, options] = mutation
      expect(["PUT", "PATCH"]).toContain(options.method.toUpperCase())
      expect(String(url)).toMatch(/\/parties\/20\/game_sessions\/202\/attendance$/)
      expect(new Headers(options.headers).get("X-CSRF-Token")).toBe(CSRF)
      expect(JSON.parse(options.body)).toEqual({ attendance: { status: "maybe" } })
    })
  })

  it("shows the choice selected (aria-pressed) and announces the confirmation in an aria-live region", async () => {
    renderPlanning()
    const s2 = await sessionElement(202)

    await act(async () => fireEvent.click(answerButtons(s2, "answer_maybe")[0]))

    await waitFor(() => expect(answerButtons(s2, "answer_maybe")[0].getAttribute("aria-pressed")).toBe("true"))
    expect(answerButtons(s2, "answer_present")[0].getAttribute("aria-pressed")).toBe("false")
    expect(answerButtons(s2, "answer_absent")[0].getAttribute("aria-pressed")).toBe("false")
    await waitFor(() => {
      const regions = [...document.querySelectorAll('[role="status"], [aria-live]')]
      expect(regions.some((region) => region.textContent.includes(labels.answer_saved))).toBe(true)
    })
  })

  it("offers no answer button on the past session S0 nor on a session A leads: one set of buttons only, for S2", async () => {
    renderPlanning()
    await sessionElement(202)

    for (const key of ["answer_present", "answer_maybe", "answer_absent"]) {
      expect(answerButtons(document.body, key)).toHaveLength(1)
    }
    const s0 = document.querySelector('[data-session-id="201"]')
    if (s0) expect(within(s0).queryAllByRole("button", { name: nameIncludes(labels.answer_maybe) })).toHaveLength(0)
  })

  it("offers no way to answer for another member (no control in the members' lines)", async () => {
    renderPlanning()
    const s2 = await sessionElement(202)

    for (const pseudo of ["Rhoswen", "Kaelen"]) {
      const line = memberLine(s2, pseudo)
      expect(line.querySelectorAll("button, input, select, a[href]")).toHaveLength(0)
    }
  })
})

describe("criterion 3: counts and detail by pseudo for the player and the game master", () => {
  const members = [
    { pseudo: "Rhoswen", readable_id: "#RHO-0001", status: "present" },
    { pseudo: "J1", readable_id: "#JUN-0001", status: "present" },
    { pseudo: "J2", readable_id: "#JDE-0002", status: "absent" },
    { pseudo: "J3", readable_id: "#JTR-0003", status: null },
    { pseudo: "Ambre", readable_id: "#AMB-0002", status: "present" },
  ]

  async function expectCountsAndDetail(role, ownStatus) {
    setClock("2026-11-01T10:00:00Z")
    const entry = session(302, "2026-11-14T19:00:00Z", { party: P2, role, ownStatus, members })
    stubServer({ upcoming: [entry], months: { "2026-11": [entry] } })
    render(<PlanningIsland labels={labels} />)
    const element = await sessionElement(302)

    const text = accessibleText(element)
    expect(text).toContain("3 présents")
    expect(text).toContain("1 absents")
    expect(text).toContain("1 sans réponse")
    expect(accessibleText(memberLine(element, "J1"))).toContain(labels.status_present)
    expect(accessibleText(memberLine(element, "J2"))).toContain(labels.status_absent)
    const j3 = accessibleText(memberLine(element, "J3"))
    expect(j3).toContain(labels.status_no_response)
    expect(j3).not.toContain(labels.status_absent)
    return element
  }

  it("A, player of P2, sees for S the counts and J1 present, J2 absent, J3 sans réponse (distinct text label)", async () => {
    await expectCountsAndDetail("player", "present")
  })

  it("the game master of P2 sees the same counts and detail by pseudo, with no answer button", async () => {
    const element = await expectCountsAndDetail("gm", "present")

    expect(answerButtons(element, "answer_maybe")).toHaveLength(0)
  })
})

describe("criterion 4: times in the time zone of the browser", () => {
  const entry = session(402, "2026-11-14T19:00:00Z", { party: P2 })
  const lateEntry = session(403, "2026-11-14T23:30:00Z", { party: P2 })
  const HOUR = (hour, minutes) => new RegExp(`\\b${hour}\\s*(h|:)\\s*${minutes}\\b`)

  async function open(timeZone, sessions) {
    setClock("2026-11-01T10:00:00Z", timeZone)
    stubServer({ upcoming: sessions, months: { "2026-11": sessions } })
    render(<PlanningIsland labels={labels} />)
  }

  it("shows 20:00 in Europe/Paris and puts the session in the cell of 14 November", async () => {
    await open("Europe/Paris", [entry])

    const element = await sessionElement(402)
    expect(element.textContent).toMatch(HOUR(20, "00"))
    expect(element.textContent).not.toMatch(HOUR(14, "00"))
    expect(accessibleText(await dayCell("2026-11-14"))).toContain(labels.role_player)
    expect(accessibleText(await dayCell("2026-11-15"))).not.toContain(labels.role_player)
  })

  it("shows 14:00 in America/New_York and puts the session in the cell of 14 November", async () => {
    await open("America/New_York", [entry])

    const element = await sessionElement(402)
    expect(element.textContent).toMatch(HOUR(14, "00"))
    expect(element.textContent).not.toMatch(HOUR(20, "00"))
    expect(accessibleText(await dayCell("2026-11-14"))).toContain(labels.role_player)
  })

  it("puts a session of 14 November 23:30 UTC in the cell of the 15th in Paris and of the 14th in New York", async () => {
    await open("Europe/Paris", [lateEntry])
    await sessionElement(403)
    expect(accessibleText(await dayCell("2026-11-15"))).toContain(labels.role_player)
    expect(accessibleText(await dayCell("2026-11-14"))).not.toContain(labels.role_player)
    cleanup()
    vi.useRealTimers()

    await open("America/New_York", [lateEntry])
    await sessionElement(403)
    expect(accessibleText(await dayCell("2026-11-14"))).toContain(labels.role_player)
    expect(accessibleText(await dayCell("2026-11-15"))).not.toContain(labels.role_player)
  })
})

describe("criterion 5: monthly calendar, today, roles in text, next month with the keyboard", () => {
  const led = session(501, "2026-10-20T18:00:00Z", { party: P1, role: "gm", ownStatus: "present" })
  const played = session(502, "2026-10-24T18:00:00Z", { party: P2 })
  const november = session(503, "2026-11-07T18:00:00Z", { party: P2 })

  function renderOctober() {
    setClock("2026-10-13T10:00:00Z")
    stubServer({ upcoming: [led, played, november], months: { "2026-10": [led, played], "2026-11": [november] } })
    render(<PlanningIsland labels={labels} />)
  }

  it("shows October first, with the cell of the 13th marked as today (aria-current=\"date\")", async () => {
    renderOctober()

    expect(await screen.findByRole("heading", { name: /octobre 2026/i })).toBeTruthy()
    const today = await dayCell("2026-10-13")
    const marked = today.getAttribute("aria-current") === "date" || today.querySelector('[aria-current="date"]')
    expect(marked).toBeTruthy()
    expect(document.querySelectorAll('[aria-current="date"]')).toHaveLength(1)
  })

  it("names in text the role on each day holding a session: table led vs table played", async () => {
    renderOctober()

    const ledDay = accessibleText(await dayCell("2026-10-20"))
    const playedDay = accessibleText(await dayCell("2026-10-24"))
    expect(ledDay).toContain(labels.role_gm)
    expect(ledDay).not.toContain(labels.role_player)
    expect(playedDay).toContain(labels.role_player)
    expect(playedDay).not.toContain(labels.role_gm)
  })

  it("« Mois suivant » is a focusable native button that shows November, its sessions and its title", async () => {
    renderOctober()
    await screen.findByRole("heading", { name: /octobre 2026/i })

    const next = screen.getByRole("button", { name: nameIncludes(labels.next_month) })
    expect(next.tagName).toBe("BUTTON")
    expect(next.getAttribute("tabindex")).not.toBe("-1")
    expect(next.disabled).toBe(false)
    act(() => next.focus())
    expect(document.activeElement).toBe(next)
    // A native button turns Enter into a click: jsdom does not, so the click
    // stands for the Enter key here.
    await act(async () => fireEvent.click(next))

    expect(await screen.findByRole("heading", { name: /novembre 2026/i })).toBeTruthy()
    expect(accessibleText(await dayCell("2026-11-07"))).toContain(labels.role_player)
    expect(screen.getByRole("button", { name: nameIncludes(labels.previous_month) }).tagName).toBe("BUTTON")
  })
})

describe("criterion 7: empty state", () => {
  it("shows the empty-state text in the upcoming list, keeps the calendar of the current month, raises no error", async () => {
    setClock("2026-11-01T10:00:00Z")
    stubServer()
    const consoleError = vi.spyOn(console, "error")

    render(<PlanningIsland labels={labels} />)

    expect(await screen.findByText(labels.empty)).toBeTruthy()
    expect(screen.getByRole("heading", { name: /novembre 2026/i })).toBeTruthy()
    expect(await dayCell("2026-11-01")).toBeTruthy()
    expect(document.querySelectorAll("[data-session-id]")).toHaveLength(0)
    expect(consoleError).not.toHaveBeenCalled()
  })
})

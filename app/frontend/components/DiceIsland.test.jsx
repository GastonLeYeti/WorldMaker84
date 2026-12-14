// Acceptance (dice in the party): the dice popup wired to the real roll.
//
// Contract fixed for the developer:
// - default export of app/frontend/components/DiceIsland.jsx, registered as
//   `dice` in the REGISTRY of app/frontend/islands.jsx. Props: `partyId`,
//   `labels` (the `library_dice` texts of fr.yml, as DicePopup) and an optional
//   `createCable` (consumer factory, as MapIsland). It renders DicePopup;
// - on mount it reads GET /parties/<partyId>/dice_rolls (Accept: application/json,
//   a JSON array of DiceRollProjection events, oldest first) into the history;
// - it subscribes to `{ channel: "PartyChannel", party_id: partyId }` and adds
//   every `dice_rolled` event to the history (once per id, whoever rolled);
//   it never sends anything on the WebSocket;
// - any click on an element `[data-dice-open]` of the document (the party bar
//   button) opens the popup;
// - a virtual roll is `fetch("/parties/<partyId>/dice_rolls", { method: "POST",
//   headers: { "X-CSRF-Token": <meta csrf-token read at this very call>,
//   "Content-Type": "application/json", Accept: "application/json" }, body })`
//   with body `{ composition: [{ sides, count }], modifier, advantage:
//   "none" | "advantage" | "disadvantage", advantage_sides }`; a physical entry
//   goes to /physical_dice_rolls with `{ dice: [{ sides, value }], modifier }`.
//   The body holds never a result, a total, a `dice` array (virtual) nor a
//   critical. The token is never kept (no Web Storage);
// - the server answer (201, DiceRollProjection) is what is shown: the dice
//   given to DiceTray3D (`roll.dice`, as `{ type: "d20", value, dropped }`) and
//   the readout carry the server values, nothing is drawn on the client. The
//   readout appears when the tray reports `onSettled`; under
//   prefers-reduced-motion: reduce the tray gets no roll and the readout shows
//   the result at once;
// - a refusal (422 or 429, `{ errors: [String] }`) shows the first message in
//   an element of role "alert", animates nothing and adds nothing to the history;
// - the critical is written in full (labels.critical_success / critical_failure);
//   there is no hit / miss verdict ("Touché", "Raté"): there is no target yet.
import { act, fireEvent, render, screen, within } from "@testing-library/react"
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest"
import DiceIsland from "./DiceIsland"
import { labels } from "./dice/diceTestKit"

// The tray stands for the 3D animation: it shows what it was asked to animate
// and lets the test settle it.
const tray = vi.hoisted(() => ({ settle: null }))
vi.mock("./dice/DiceTray3D", () => ({
  default: ({ roll, onSettled }) => {
    tray.settle = () => onSettled?.(roll)
    return (
      <div data-testid="tray" data-animating={roll ? "yes" : "no"}>
        {roll ? roll.dice.map((d) => `${d.type}:${d.value}${d.dropped ? "x" : ""}`).join(",") : ""}
      </div>
    )
  },
}))

const PARTY_ID = 42

const event = (over = {}) => ({
  event: "dice_rolled", id: 100, mode: "virtual", author: "Maëlle",
  composition: [{ sides: 20, count: 1 }], modifier: 2, advantage: "none", advantage_sides: null,
  dice: [{ sides: 20, value: 17, kept: true }], total: 19, critical: null, created_at: "2026-12-01T20:00:00Z", ...over,
})

let fetchMock
let handlers

// A consumer whose subscription lets the test push a channel message.
function cable() {
  const consumer = {
    subscriptions: { create: vi.fn((identifier, h) => { handlers = h; return { unsubscribe() {}, perform: vi.fn(), send: vi.fn() } }) },
    disconnect() {},
  }
  return () => consumer
}

function respond(status, body) {
  return Promise.resolve({ ok: status < 300, status, json: () => Promise.resolve(body) })
}

function install({ history = [], post = () => respond(201, event()) } = {}) {
  fetchMock = vi.fn((url, init = {}) => ((init.method ?? "GET") === "GET" ? respond(200, history) : post(url, init)))
  vi.stubGlobal("fetch", fetchMock)
}

const posts = () => fetchMock.mock.calls.filter(([, init]) => init?.method === "POST")

async function mount(props = {}) {
  const view = render(<DiceIsland partyId={PARTY_ID} labels={labels} createCable={cable()} {...props} />)
  await act(async () => {})
  return view
}

async function openAndRoll() {
  fireEvent.click(screen.getByRole("button", { name: "Lancer les dés" }))
  await act(async () => { fireEvent.click(screen.getByRole("button", { name: "Lancer" })) })
}

function reducedMotion(on) {
  window.matchMedia = vi.fn((query) => ({ matches: on && query.includes("prefers-reduced-motion"), media: query, addEventListener() {}, removeEventListener() {}, addListener() {}, removeListener() {} }))
}

describe("DiceIsland", () => {
  beforeEach(() => {
    window.localStorage.clear()
    document.head.innerHTML = '<meta name="csrf-token" content="tok-1">'
    HTMLDialogElement.prototype.showModal = function showModal() { this.setAttribute("open", "") }
    HTMLDialogElement.prototype.close = function close() { this.removeAttribute("open"); this.dispatchEvent(new Event("close")) }
    reducedMotion(false)
    handlers = null
    install()
  })
  afterEach(() => { vi.unstubAllGlobals(); document.body.innerHTML = "" })

  it("loads the history of the party and subscribes to its channel, receive only", async () => {
    install({ history: [event({ id: 1, author: "Ancien" }), event({ id: 2, author: "Récent" })] })
    const consumer = cable()
    await mount({ createCable: consumer })

    expect(fetchMock).toHaveBeenCalledWith(`/parties/${PARTY_ID}/dice_rolls`, expect.objectContaining({ headers: expect.objectContaining({ Accept: "application/json" }) }))
    expect(consumer().subscriptions.create).toHaveBeenCalledWith({ channel: "PartyChannel", party_id: PARTY_ID }, expect.any(Object))
    fireEvent.click(screen.getByRole("button", { name: "Lancer les dés" }))
    const rows = screen.getAllByRole("listitem").map((li) => li.textContent)
    expect(rows.findIndex((r) => r.includes("Récent"))).toBeLessThan(rows.findIndex((r) => r.includes("Ancien")))
  })

  it("opens the popup from any element [data-dice-open] of the page", async () => {
    document.body.insertAdjacentHTML("beforeend", '<button type="button" data-dice-open>Dés</button>')
    await mount()
    expect(document.querySelector("dialog").open).toBe(false)

    fireEvent.click(document.querySelector("[data-dice-open]"))

    expect(document.querySelector("dialog").open).toBe(true)
  })

  describe("the request (criterion: the composition goes to the server, never a result)", () => {
    it("posts the composition with the CSRF token read at the call, and nothing else", async () => {
      await mount()
      document.head.querySelector("meta").setAttribute("content", "tok-2")
      await openAndRoll()

      expect(posts()).toHaveLength(1)
      const [url, init] = posts()[0]
      expect(url).toBe(`/parties/${PARTY_ID}/dice_rolls`)
      expect(init.headers["X-CSRF-Token"]).toBe("tok-2")
      expect(init.headers["Content-Type"]).toBe("application/json")
      const body = JSON.parse(init.body)
      expect(body).toMatchObject({ composition: [{ sides: 20, count: 1 }], modifier: 0, advantage: "none" })
      ;["dice", "total", "critical", "result", "value", "values", "seed"].forEach((key) => expect(body).not.toHaveProperty(key))
      expect(window.localStorage.length).toBe(0)
    })

    it("asks for the advantage on the chosen die type", async () => {
      await mount()
      fireEvent.click(screen.getByRole("button", { name: "Lancer les dés" }))
      fireEvent.click(within(screen.getByRole("group", { name: "Avantage ou désavantage" })).getByRole("button", { name: "Avantage" }))
      await act(async () => { fireEvent.click(screen.getByRole("button", { name: "Lancer" })) })

      expect(JSON.parse(posts()[0][1].body)).toMatchObject({ advantage: "advantage", advantage_sides: 20 })
    })

    it("sends a physical entry to its own route, the values being the user's", async () => {
      install({ post: () => respond(201, event({ id: 7, mode: "physical", total: 15, dice: [{ sides: 20, value: 15, kept: true }] })) })
      await mount()
      fireEvent.click(screen.getByRole("button", { name: "Lancer les dés" }))
      fireEvent.click(screen.getByRole("button", { name: "Lancer physique" }))
      fireEvent.change(screen.getByLabelText("Résultats de vos dés"), { target: { value: "15" } })
      await act(async () => { fireEvent.click(screen.getByRole("button", { name: "Enregistrer le lancer" })) })

      const [url, init] = posts()[0]
      expect(url).toBe(`/parties/${PARTY_ID}/physical_dice_rolls`)
      expect(init.headers["X-CSRF-Token"]).toBe("tok-1")
      expect(JSON.parse(init.body)).toMatchObject({ dice: [{ sides: 20, value: 15 }], modifier: 0 })
    })
  })

  describe("the answer (criterion: exactly the server values, animated then read)", () => {
    const answer = event({
      id: 55, modifier: 3, advantage: "advantage", advantage_sides: 20, total: 20,
      dice: [{ sides: 20, value: 17, kept: true }, { sides: 20, value: 6, kept: false }],
    })

    it("animates the dice the server drew, then shows the server total", async () => {
      install({ post: () => respond(201, answer) })
      await mount()
      await openAndRoll()

      expect(screen.getByTestId("tray").dataset.animating).toBe("yes")
      expect(screen.getByTestId("tray").textContent).toBe("d20:17,d20:6x")
      expect(document.querySelector(".dice-readout__figure")).toBeNull()

      await act(async () => { tray.settle() })

      expect(document.querySelector(".dice-readout__figure").textContent).toBe("20")
    })

    it("shows the result at once under prefers-reduced-motion, the tray getting nothing to animate", async () => {
      reducedMotion(true)
      install({ post: () => respond(201, answer) })
      await mount()
      await openAndRoll()

      expect(screen.getByTestId("tray").dataset.animating).toBe("no")
      expect(document.querySelector(".dice-readout__figure").textContent).toBe("20")
    })

    it("lists the roll once in the history although the broadcast echoes it", async () => {
      install({ post: () => respond(201, answer) })
      await mount()
      await openAndRoll()
      await act(async () => { tray.settle(); handlers.received(answer) })

      expect(screen.getAllByRole("listitem").filter((li) => li.textContent.includes("Maëlle"))).toHaveLength(1)
    })
  })

  describe("the channel", () => {
    it("adds a dice_rolled event received from the table to the history", async () => {
      await mount()
      fireEvent.click(screen.getByRole("button", { name: "Lancer les dés" }))
      expect(screen.queryByText("Bastien")).toBeNull()

      await act(async () => { handlers.received(event({ id: 9, author: "Bastien", total: 11, dice: [{ sides: 20, value: 9, kept: true }], modifier: 2 })) })

      const row = screen.getAllByRole("listitem").find((li) => li.textContent.includes("Bastien"))
      expect(row.textContent).toContain("11")
    })

    it("ignores any other event and sends nothing", async () => {
      const consumer = cable()
      await mount({ createCable: consumer })
      await act(async () => { handlers.received({ event: "token_moved", token_id: 1, x: 1, y: 1 }) })

      expect(consumer().subscriptions.create).toHaveBeenCalledTimes(1)
    })
  })

  describe("a refusal of the server", () => {
    it.each([
      [422, "Un lancer compte 10 dés au maximum, second jet de l'avantage compris."],
      [429, "Trop de lancers : patientez une minute."],
    ])("shows the message of a %i in an alert and animates nothing", async (status, message) => {
      install({ post: () => respond(status, { errors: [message] }) })
      await mount()
      await openAndRoll()

      expect(screen.getByRole("alert").textContent).toContain(message)
      expect(screen.getByTestId("tray").dataset.animating).toBe("no")
      expect(document.querySelector(".dice-readout__figure")).toBeNull()
      expect(screen.queryAllByRole("listitem").filter((li) => li.textContent.includes("Maëlle"))).toHaveLength(0)
    })
  })

  describe("the critical (decision 29)", () => {
    it.each([
      ["success", "Réussite critique", 20],
      ["failure", "Échec critique", 1],
    ])("writes a %s in full", async (critical, text, face) => {
      install({ post: () => respond(201, event({ critical, total: face, modifier: 0, dice: [{ sides: 20, value: face, kept: true }] })) })
      reducedMotion(true)
      await mount()
      await openAndRoll()

      expect(screen.getByText(text)).toBeTruthy()
    })

    it("shows no critical for an ordinary roll", async () => {
      reducedMotion(true)
      await mount()
      await openAndRoll()

      expect(screen.queryByText(/critique/i)).toBeNull()
    })
  })

  describe("no hit or miss verdict (no target yet)", () => {
    it.each([["success", 20], ["failure", 1], [null, 12]])("never says Touché or Raté (critical %s)", async (critical, face) => {
      install({ post: () => respond(201, event({ critical, total: face, modifier: 0, dice: [{ sides: 20, value: face, kept: true }] })) })
      reducedMotion(true)
      await mount()
      await openAndRoll()

      expect(document.body.textContent).not.toMatch(/touché|raté|manqué|réussi\b/i)
    })
  })
})

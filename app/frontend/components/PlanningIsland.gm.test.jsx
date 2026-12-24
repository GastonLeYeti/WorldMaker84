// Planning screen of a game master (ticket "Écran Planning : réponse de
// présence du MJ sur ses séances et pop-up proposant d'annuler la séance").
import { act, cleanup, fireEvent, render, screen, waitFor, within } from "@testing-library/react"
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest"
import PlanningIsland from "./PlanningIsland"

const labels = {
  answers_group: "Votre réponse", answer_present: "Je serai là", answer_maybe: "Peut-être", answer_absent: "Absent",
  answer_saved: "Réponse enregistrée", answer_error: "Réponse refusée",
  status_present: "Présent", status_maybe: "Peut-être", status_absent: "Absent", status_no_response: "Sans réponse",
  count_present: "%{count} présents", count_maybe: "%{count} peut-être", count_absent: "%{count} absents", count_no_response: "%{count} sans réponse",
}
const gmLabels = {
  cancel_title: "Annuler la séance ?", cancel_when: "%{party}, %{date} à %{time}.", cancel_choice: "Annuler ou garder.",
  cancel_keep: "Garder la séance", cancel_confirm: "Annuler la séance", cancel_close: "Fermer",
  cancel_error: "Annulation refusée", cancelled: "Séance annulée : %{party}, %{date}.",
}

const LED = { id: 10, name: "Les Cendres de Valmorne" }
const PLAYED = { id: 20, name: "La Marche des Neuf Portes" }

// Fake server holding the sessions: an answer changes the account's status, a
// deletion removes the session. +refuse+ makes every mutation fail.
function stubServer({ refuse = false } = {}) {
  const server = {
    mutations: [],
    sessions: [
      { id: 101, party: LED, role: "gm", own: "present", starts_at: "2026-11-14T19:00:00Z" },
      { id: 202, party: PLAYED, role: "player", own: null, starts_at: "2026-11-21T19:00:00Z" },
    ],
  }
  const serialize = ({ own, ...session }) => {
    const members = [{ pseudo: "Compte", readable_id: "#COM-0001", status: own }, { pseudo: "Ambre", readable_id: "#AMB-0002", status: "present" }]
    const tally = (status) => members.filter((member) => member.status === status).length
    return { ...session, duration_minutes: 180, location: "online", own_status: own, members,
             counts: { present: tally("present"), maybe: tally("maybe"), absent: tally("absent"), no_response: tally(null) } }
  }
  vi.stubGlobal("fetch", vi.fn(async (url, options = {}) => {
    const method = options.method || "GET"
    if (method === "GET") return { ok: true, json: async () => ({ sessions: server.sessions.map(serialize) }) }
    server.mutations.push([method, String(url), options.body && JSON.parse(options.body)])
    if (refuse) return { ok: false, json: async () => ({}) }
    const id = Number(String(url).match(/game_sessions\/(\d+)/)[1])
    if (method === "DELETE") {
      server.sessions = server.sessions.filter((session) => session.id !== id)
      return { ok: true }
    }
    const { status } = JSON.parse(options.body).attendance
    server.sessions = server.sessions.map((session) => (session.id === id ? { ...session, own: status } : session))
    return { ok: true, json: async () => ({ status }) }
  }))
  return server
}

const card = (id) => document.querySelector(`[data-session-id="${id}"]`)
const answerButton = (id, name) => within(card(id)).getByRole("button", { name })
const press = async (button) => act(async () => fireEvent.click(button))

async function open(props = { gmLabels }) {
  render(<PlanningIsland labels={labels} {...props} />)
  await waitFor(() => expect(card(202)).toBeTruthy())
}

async function openPopup() {
  await open()
  await press(answerButton(101, "Absent"))
  return screen.getByRole("dialog", { name: gmLabels.cancel_title })
}

beforeEach(() => {
  document.head.innerHTML = '<meta name="csrf-token" content="tok">'
  vi.useFakeTimers({ now: new Date("2026-11-01T10:00:00Z"), toFake: ["Date"] })
  HTMLDialogElement.prototype.showModal = function showModal() { this.setAttribute("open", "") }
  HTMLDialogElement.prototype.close = function close() { this.removeAttribute("open"); this.dispatchEvent(new Event("close")) }
})

afterEach(() => {
  cleanup()
  vi.useRealTimers()
  vi.unstubAllGlobals()
})

describe("answers", () => {
  it("shows the game master present by default, with the three answers", async () => {
    stubServer()
    await open()

    expect(answerButton(101, "Je serai là").getAttribute("aria-pressed")).toBe("true")
    expect(answerButton(101, "Peut-être").getAttribute("aria-pressed")).toBe("false")
    expect(answerButton(101, "Absent").getAttribute("aria-pressed")).toBe("false")
  })

  it("records « maybe » without any popup", async () => {
    const server = stubServer()
    await open()
    await press(answerButton(101, "Peut-être"))

    expect(screen.queryByRole("dialog")).toBeNull()
    expect(server.mutations).toEqual([["PUT", "/parties/10/game_sessions/101/attendance", { attendance: { status: "maybe" } }]])
  })

  it("never opens the popup on a session the account plays: its absence is recorded at once", async () => {
    const server = stubServer()
    await open()
    await press(answerButton(202, "Absent"))

    expect(screen.queryByRole("dialog")).toBeNull()
    expect(server.mutations).toEqual([["PUT", "/parties/20/game_sessions/202/attendance", { attendance: { status: "absent" } }]])
  })
})

describe("popup of the game master who will be absent", () => {
  it("is a modal dialog named by its title, that names the session, and records nothing when it opens", async () => {
    const server = stubServer()
    const popup = await openPopup()

    expect(popup.getAttribute("aria-modal")).toBe("true")
    expect(popup.textContent).toContain("Les Cendres de Valmorne, samedi 14 novembre")
    expect(server.mutations).toEqual([])
    expect(answerButton(101, "Je serai là").getAttribute("aria-pressed")).toBe("true")
  })

  it("closed without a choice, changes nothing and gives the focus back to « absent »", async () => {
    const server = stubServer()
    await openPopup()
    await press(screen.getByRole("button", { name: "Fermer" }))

    expect(screen.queryByRole("dialog")).toBeNull()
    expect(server.mutations).toEqual([])
    expect(document.activeElement).toBe(answerButton(101, "Absent"))
    expect(answerButton(101, "Je serai là").getAttribute("aria-pressed")).toBe("true")
  })

  it("keeps the session: the absence is recorded, shown in the detail and counted", async () => {
    const server = stubServer()
    await openPopup()
    expect(card(101).textContent).toContain("2 présents")
    await press(screen.getByRole("button", { name: "Garder la séance" }))

    expect(server.mutations).toEqual([["PUT", "/parties/10/game_sessions/101/attendance", { attendance: { status: "absent" } }]])
    expect(screen.queryByRole("dialog")).toBeNull()
    expect(document.activeElement).toBe(answerButton(101, "Absent"))
    await waitFor(() => expect(card(101).textContent).toContain("1 présents"))
    expect(within(card(101)).getByText("Compte").closest("li").textContent).toContain("Absent")
  })

  it("cancels the session: it leaves the list and the calendar, and the confirmation is announced", async () => {
    const server = stubServer()
    await openPopup()
    await press(screen.getByRole("button", { name: "Annuler la séance" }))

    expect(server.mutations).toEqual([["DELETE", "/parties/10/game_sessions/101", undefined]])
    expect(card(101)).toBeNull()
    expect(card(202)).toBeTruthy()
    expect(document.querySelector('[data-date="2026-11-14"]').textContent).not.toContain(LED.name)
    const status = screen.getAllByRole("status").map((region) => region.textContent)
    expect(status).toContain("Séance annulée : Les Cendres de Valmorne, samedi 14 novembre.")
    expect(document.activeElement.id).toBe("planning-upcoming-title")
  })

  it("stays open with the reason when the server refuses, and changes nothing", async () => {
    stubServer({ refuse: true })
    await openPopup()
    await press(screen.getByRole("button", { name: "Annuler la séance" }))
    expect(screen.getByRole("alert").textContent).toBe("Annulation refusée")
    await press(screen.getByRole("button", { name: "Garder la séance" }))

    expect(screen.getByRole("alert").textContent).toBe("Réponse refusée")
    expect(card(101)).toBeTruthy()
    expect(answerButton(101, "Je serai là").getAttribute("aria-pressed")).toBe("true")
  })
})

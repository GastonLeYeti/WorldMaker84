// "Prochaine séance" block of a player's Partie tab.
import { act, cleanup, fireEvent, render, screen, waitFor, within } from "@testing-library/react"
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest"
import PlanningNextSession from "./PlanningNextSession"

const labels = {
  answers_group: "Votre réponse", answer_present: "Je serai là", answer_maybe: "Peut-être", answer_absent: "Absent",
  answer_saved: "Enregistrée", answer_error: "Réponse refusée", members_title: "Réponses du groupe",
  status_present: "Présent", status_maybe: "Peut-être", status_absent: "Absent", status_no_response: "Sans réponse",
  count_present: "Présents : %{count}", count_maybe: "Peut-être : %{count}", count_absent: "Absents : %{count}", count_no_response: "Sans réponse : %{count}",
  location_online: "En ligne", duration: "%{minutes} min", empty: "Aucune séance à venir", proposed_by: "Proposée par %{pseudo}",
  state_none: "Pas encore répondu", state_present: "Vous serez là", state_maybe: "Peut-être là", state_absent: "Pas là",
}

// The table of the ticket: the game master and one player absent, one present, the reader without answer.
function nextSession(own = null) {
  const members = [["Rhoswen", "absent"], ["Ambre", "present"], ["Kaelen", "absent"], ["Oren", own]]
    .map(([pseudo, status], index) => ({ pseudo, readable_id: `#ABC-000${index}`, status }))
  const tally = (status) => members.filter((member) => member.status === status).length
  return { id: 7, starts_at: "2026-11-14T18:30:00Z", duration_minutes: 180, location: "online", party: { id: 3, name: "Valmorne" },
           role: "player", own_status: own, members,
           counts: { present: tally("present"), maybe: tally("maybe"), absent: tally("absent"), no_response: tally(null) } }
}

const show = (session) => render(<PlanningNextSession partyId={3} session={session} gameMaster="Rhoswen" labels={labels} />)
const line = (pseudo) => within(screen.getByRole("list", { name: labels.members_title })).getByText(pseudo).closest("li").textContent
const ORIGINAL_TZ = process.env.TZ

beforeEach(() => { document.head.innerHTML = '<meta name="csrf-token" content="tok">' })
afterEach(() => { cleanup(); vi.unstubAllGlobals(); process.env.TZ = ORIGINAL_TZ })

describe("PlanningNextSession", () => {
  it("lists every member with a written status, « sans réponse » apart from « absent », and counts one present", () => {
    show(nextSession())

    expect(line("Rhoswen")).toContain("Absent")
    expect(line("Ambre")).toContain("Présent")
    expect(line("Kaelen")).toContain("Absent")
    expect(line("Oren")).toContain("Sans réponse")
    expect(screen.getByText("Présents : 1")).toBeTruthy()
    expect(screen.getByText("Proposée par Rhoswen")).toBeTruthy()
    expect(screen.getByRole("status").textContent).toBe("Pas encore répondu")
  })

  it("records « maybe » for the member, then shows what the server reads back", async () => {
    const fetchMock = vi.fn(async (_url, options = {}) => (options.method === "PUT"
      ? { ok: true, json: async () => ({ status: "maybe" }) }
      : { ok: true, json: async () => ({ session: nextSession("maybe") }) }))
    vi.stubGlobal("fetch", fetchMock)
    show(nextSession())
    await act(async () => fireEvent.click(screen.getByRole("button", { name: "Peut-être" })))

    const [url, options] = fetchMock.mock.calls[0]
    expect(url).toBe("/parties/3/game_sessions/7/attendance")
    expect(JSON.parse(options.body)).toEqual({ attendance: { status: "maybe" } })
    expect(fetchMock.mock.calls[1][0]).toBe("/parties/3/next_session")
    expect(screen.getByRole("button", { name: "Peut-être" }).getAttribute("aria-pressed")).toBe("true")
    expect(screen.getByRole("status").textContent).toBe("Peut-être là")
    await waitFor(() => expect(line("Oren")).toContain("Peut-être"))
    expect(screen.queryByRole("dialog")).toBeNull()
  })

  it("says so when the answer is refused, and keeps the previous state", async () => {
    vi.stubGlobal("fetch", vi.fn(async () => ({ ok: false, json: async () => ({}) })))
    show(nextSession())
    await act(async () => fireEvent.click(screen.getByRole("button", { name: "Absent" })))

    expect(screen.getByRole("alert").textContent).toBe("Réponse refusée")
    expect(screen.getByRole("status").textContent).toBe("Pas encore répondu")
  })

  it.each([["Europe/Paris", "19:30"], ["America/New_York", "13:30"]])("shows 18:30 UTC in %s as %s", (timeZone, time) => {
    process.env.TZ = timeZone
    show(nextSession())

    expect(document.querySelector("time").textContent).toContain(time)
  })

  it("shows an empty state and no answer button without a session to come", () => {
    show(null)

    expect(screen.getByText("Aucune séance à venir")).toBeTruthy()
    expect(screen.queryAllByRole("button")).toHaveLength(0)
  })
})

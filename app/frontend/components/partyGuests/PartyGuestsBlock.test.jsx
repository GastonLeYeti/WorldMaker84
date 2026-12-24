// « Joueurs et invitations » block, island side. The page side (props handed
// by the server, no e-mail address) is
// spec/requests/party_tab/gm_party_tab_players_spec.rb.
import { act, fireEvent, render, screen, waitFor, within } from "@testing-library/react"
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest"
import { mountIslands, unmountIslands } from "../../islands"
import PartyGuestsBlock from "./PartyGuestsBlock"

// Each label is its own key; the interpolated ones keep their variables.
const TEMPLATES = {
  count: "%{count} sur %{max} joueurs", full: "Table complète : %{max}", invite: "Inviter", invite_person: "Inviter %{pseudo}",
  remove: "Retirer", remove_person: "Retirer %{pseudo} de la liste", revoke: "Révoquer", revoke_person: "Révoquer l'invitation de %{pseudo}",
  invited: "Invitation envoyée à %{pseudo}", removed: "%{pseudo} retiré", revoked: "Invitation de %{pseudo} révoquée", refusal: "%{pseudo} : %{reason}",
}
const labels = new Proxy(TEMPLATES, { get: (target, key) => target[key] ?? String(key) })

const ANA = { pseudo: "Ana", readable_id: "#ANA-0001" }
const BOB = { pseudo: "Bob", readable_id: "#BOB-0002" }
const CLEO = { id: 9, pseudo: "Cléo", readable_id: "#CLE-0003" }

let routes

// Answers a "METHOD path" with [status, body]; anything unknown fails the test.
function serve(method, path, status, body = {}) {
  routes[`${method} ${path}`] = [status, body]
}

function show(props = {}) {
  render(<PartyGuestsBlock partyId={7} players={{ count: 3, max: 10 }} prepared={[]} pending={[]} labels={labels} {...props} />)
  return screen.findByRole("button", { name: /code_(generate|copy)$/ })
}

const list = (name) => screen.queryByRole("list", { name })
const click = async (name) => act(async () => fireEvent.click(screen.getByRole("button", { name })))
const requestsSent = () => fetch.mock.calls.filter(([, { method }]) => method !== "GET").map(([path, { method, body }]) => [method, path, body && JSON.parse(body)])

async function invite(typed) {
  fireEvent.change(screen.getByLabelText("field_label"), { target: { value: typed } })
  await click("Inviter")
}

beforeEach(() => {
  document.head.innerHTML = '<meta name="csrf-token" content="token">'
  routes = {}
  serve("GET", "/parties/7/code", 200, { code: null })
  vi.stubGlobal("fetch", vi.fn(async (path, { method }) => {
    const [status, body] = routes[`${method} ${path}`]
    return { ok: status < 400, status, json: async () => body }
  }))
})

afterEach(() => vi.unstubAllGlobals())

describe("inviting by readable identifier", () => {
  it("sends the normalized identifier with the CSRF token, then lists the person as pending", async () => {
    serve("POST", "/parties/7/invitations", 201, { invitation: CLEO })
    await show()
    await invite("cle-0003")

    expect(requestsSent()).toEqual([["POST", "/parties/7/invitations", { party_invitation: { readable_id: "#CLE-0003" } }]])
    expect(fetch.mock.lastCall[1].headers["X-CSRF-Token"]).toBe("token")
    expect(list("pending_title").textContent).toContain("Cléo#CLE-0003")
    expect(screen.getByText("Invitation envoyée à Cléo").getAttribute("role")).toBe("status")
    expect(screen.getByLabelText("field_label").value).toBe("")
  })

  it.each([
    ["the reason written by the server", 422, { error: "Aucun compte." }, "Aucun compte."],
    ["the rate limit", 429, {}, "rate_limited"],
    ["an unexpected failure", 500, {}, "failed"],
  ])("writes %s next to the field and lists nobody", async (_, status, body, message) => {
    serve("POST", "/parties/7/invitations", status, body)
    await show()
    await invite("#ZZZ-9999")

    const field = screen.getByLabelText("field_label")
    expect(screen.getByText(message).getAttribute("role")).toBe("alert")
    expect(field.getAttribute("aria-describedby")).toContain(screen.getByText(message).id)
    expect(field.getAttribute("aria-invalid")).toBe("true")
    expect(field.value).toBe("#ZZZ-9999")
    expect(document.activeElement).toBe(field)
    expect(list("pending_title")).toBeNull()
  })

  it("asks for an identifier without any request when the field is empty", async () => {
    await show()
    await invite("  ")

    expect(screen.getByText("blank")).toBeTruthy()
    expect(requestsSent()).toEqual([])
  })
})

describe("the list prepared at the creation", () => {
  it("shows both people as not invited, invites the first and drops the second", async () => {
    serve("POST", "/parties/7/invitations", 201, { invitation: { id: 4, ...ANA } })
    serve("DELETE", "/parties/7/prepared_invitees", 200, { prepared_invitees: [] })
    await show({ prepared: [ANA, BOB] })
    expect(within(list("prepared_title")).getAllByText("not_invited")).toHaveLength(2)
    expect(list("pending_title")).toBeNull()

    await click("Inviter Ana")
    expect(list("prepared_title").textContent).not.toContain("Ana")
    expect(list("pending_title").textContent).toContain("Ana#ANA-0001")
    expect(document.activeElement).toBe(screen.getByRole("heading", { name: "prepared_title" }))

    await click("Retirer Bob de la liste")
    expect(list("prepared_title")).toBeNull()
    expect(screen.getByText("prepared_empty")).toBeTruthy()
    expect(list("pending_title").textContent).not.toContain("Bob")
    expect(requestsSent()).toEqual([
      ["POST", "/parties/7/invitations", { party_invitation: { readable_id: "#ANA-0001" } }],
      ["DELETE", "/parties/7/prepared_invitees", { readable_id: "#BOB-0002" }],
    ])
  })

  it("keeps the person and names it in the refusal", async () => {
    serve("POST", "/parties/7/invitations", 422, { error: "Déjà membre." })
    await show({ prepared: [ANA] })
    await click("Inviter Ana")

    expect(screen.getByText("Ana : Déjà membre.").getAttribute("role")).toBe("alert")
    expect(list("prepared_title").textContent).toContain("Ana")
  })
})

describe("revoking a pending invitation", () => {
  it("removes it once the server agreed", async () => {
    serve("DELETE", "/parties/7/invitations/9", 204)
    await show({ pending: [CLEO] })
    await click("Révoquer l'invitation de Cléo")

    expect(list("pending_title")).toBeNull()
    expect(screen.getByText("Invitation de Cléo révoquée").getAttribute("role")).toBe("status")
  })

  it.each([[422, true], [500, false]])("explains a refusal (%i) and drops the row only when it is out of date", async (status, dropped) => {
    serve("DELETE", "/parties/7/invitations/9", status, { error: "Refus." })
    await show({ pending: [CLEO] })
    await click("Révoquer l'invitation de Cléo")

    expect(screen.getByText("Cléo : Refus.")).toBeTruthy()
    expect(list("pending_title") === null).toBe(dropped)
  })
})

describe("the seats", () => {
  it("shows the count; at 10, closes every way to invite and writes why, but still revokes", async () => {
    await show({ players: { count: 10, max: 10 }, prepared: [ANA], pending: [CLEO] })

    const reason = screen.getByText("Table complète : 10")
    expect(screen.getByText("10 sur 10 joueurs")).toBeTruthy()
    expect(screen.getByLabelText("field_label").disabled).toBe(true)
    expect(screen.getByLabelText("field_label").getAttribute("aria-describedby")).toContain(reason.id)
    expect(screen.getByRole("button", { name: "Inviter" }).disabled).toBe(true)
    expect(screen.getByRole("button", { name: "Inviter Ana" }).disabled).toBe(true)
    expect(screen.getByRole("button", { name: "Révoquer l'invitation de Cléo" }).disabled).toBe(false)
  })

  it("offers no control and reads no code on a closed party", () => {
    render(<PartyGuestsBlock partyId={7} closed players={{ count: 3, max: 10 }} prepared={[ANA]} pending={[CLEO]} labels={labels} />)

    expect(screen.getByText("closed")).toBeTruthy()
    expect(screen.queryAllByRole("button")).toHaveLength(0)
    expect(fetch).not.toHaveBeenCalled()
  })
})

describe("the party code", () => {
  beforeEach(() => serve("GET", "/parties/7/code", 200, { code: "OLDCODE" }))

  it("copies the code, announces it, then replaces it only once confirmed", async () => {
    const writeText = vi.fn(async () => {})
    vi.stubGlobal("navigator", { clipboard: { writeText } })
    serve("POST", "/parties/7/code", 201, { code: "NEWCODE" })
    await show()

    await click("code_copy")
    expect(writeText).toHaveBeenCalledWith("OLDCODE")
    expect(screen.getByText("code_copied").getAttribute("role")).toBe("status")

    await click("code_regenerate")
    expect(requestsSent()).toEqual([])
    expect(document.activeElement).toBe(screen.getByRole("button", { name: "cancel" }))
    await click("code_regenerate")
    expect(screen.getByText("NEWCODE")).toBeTruthy()
    expect(screen.queryByText("OLDCODE")).toBeNull()
    expect(screen.getByText("code_regenerated").getAttribute("role")).toBe("status")
  })

  it("keeps the code when the revocation is cancelled, removes it once confirmed", async () => {
    serve("DELETE", "/parties/7/code", 204)
    await show()
    await click("code_revoke")
    await click("cancel")
    await waitFor(() => expect(document.activeElement).toBe(screen.getByRole("button", { name: "code_revoke" })))
    expect(screen.getByText("OLDCODE")).toBeTruthy()

    await click("code_revoke")
    await click("code_revoke")
    expect(screen.queryByText("OLDCODE")).toBeNull()
    expect(screen.getByRole("button", { name: "code_generate" })).toBeTruthy()
  })

  it("says when the code could not be read, and reads it again on demand", async () => {
    serve("GET", "/parties/7/code", 500)
    render(<PartyGuestsBlock partyId={7} players={{ count: 0, max: 10 }} prepared={[]} pending={[]} labels={labels} />)
    await screen.findByText("code_unreadable")

    serve("GET", "/parties/7/code", 200, { code: "OLDCODE" })
    await click("code_retry")
    expect(screen.getByText("OLDCODE")).toBeTruthy()
  })
})

it("mounts again with the current lists when the page comes back from the Turbo cache", async () => {
  serve("DELETE", "/parties/7/invitations/9", 204)
  const props = { partyId: 7, players: { count: 0, max: 10 }, prepared: [], pending: [CLEO], labels: { ...TEMPLATES, pending_title: "En attente" } }
  document.body.innerHTML = '<div data-island="party-guests"></div>'
  document.querySelector("[data-island]").dataset.islandProps = JSON.stringify(props)
  await act(async () => mountIslands())
  await click("Révoquer l'invitation de Cléo")
  await act(async () => unmountIslands())
  await act(async () => mountIslands())

  expect(document.body.textContent).toContain("En attente")
  expect(document.body.textContent).not.toContain("Cléo")
  await act(async () => unmountIslands())
})

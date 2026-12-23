import { afterEach, beforeEach, describe, expect, it, vi } from "vitest"

import PartyGuestsController from "../../javascript/controllers/party_guests_controller"

const MESSAGES = {
  unknown: "Inconnu : %{readable_id}", rate_limited: "Trop de vérifications", failed: "Échec",
  added: "%{pseudo} ajouté", removed: "%{pseudo} retiré", remove: "Retirer %{pseudo}", count: "%{count} / 10",
}
const ROW = `<li data-party-guests-target="row"><div class="ds-list-row__title"></div>
  <div class="ds-list-row__detail"></div><button type="button">Retirer</button></li>`

let controller

// The screen reduced to what the controller reads and writes.
function renderScreen() {
  history.replaceState(null, "", "/parties/new?step=2&universe_id=blank")
  document.body.innerHTML = `<main><div id="guests" data-party-guests-lookup-url-value="/account_lookup"
      data-party-guests-own-value="#MJX-0001" data-party-guests-max-value="10">
    <input data-party-guests-target="input"><p data-party-guests-target="error"></p>
    <p data-party-guests-target="status"></p><span data-party-guests-target="count"></span>
    <p data-party-guests-target="empty"></p><p data-party-guests-target="full" hidden></p>
    <ul data-party-guests-target="list"></ul><template data-party-guests-target="template">${ROW}</template>
  </div><a href="/parties/new?step=3&universe_id=blank">Continuer</a></main>`
  const element = document.getElementById("guests")
  element.setAttribute("data-party-guests-messages-value", JSON.stringify(MESSAGES))
  return new PartyGuestsController(element, "party-guests")
}

function answer(status, body = {}) {
  fetch.mockResolvedValueOnce({ ok: status === 200, status, json: async () => body })
}

function submit(readableId) {
  controller.inputTarget.value = readableId
  return controller.add({ preventDefault: () => {} })
}

const guestsIn = (address) => new URL(address, location.origin).searchParams.getAll("invitee_ids[]")
const nextStepLink = () => document.querySelector("main a").getAttribute("href")

beforeEach(() => {
  vi.stubGlobal("fetch", vi.fn())
  controller = renderScreen()
})

afterEach(() => vi.unstubAllGlobals())

describe("party-guests controller", () => {
  it("adds the person found, as text only, and carries the list in the links and the address", async () => {
    answer(200, { account: { pseudo: "<b>Ana</b>", readable_id: "#ANA-1234" } })
    await submit("#ana-1234")

    const row = controller.rowTargets[0]
    expect(row.querySelector(".ds-list-row__title").textContent).toBe("<b>Ana</b>")
    expect(row.querySelector("b")).toBeNull()
    expect(row.querySelector("button").getAttribute("aria-label")).toBe("Retirer <b>Ana</b>")
    expect(guestsIn(nextStepLink())).toEqual(["#ANA-1234"])
    expect(guestsIn(location.href)).toEqual(["#ANA-1234"])
    expect(controller.emptyTarget.hidden).toBe(true)
    expect(controller.inputTarget.value).toBe("")
  })

  it("removes a person, empties the links and gives the focus back to the field", async () => {
    answer(200, { account: { pseudo: "Ana", readable_id: "#ANA-1234" } })
    await submit("#ANA-1234")
    controller.remove({ currentTarget: controller.rowTargets[0].querySelector("button") })

    expect(controller.rowTargets).toHaveLength(0)
    expect(guestsIn(nextStepLink())).toEqual([])
    expect(guestsIn(location.href)).toEqual([])
    expect(controller.statusTarget.textContent).toBe("Ana retiré 0 / 10")
    expect(document.activeElement).toBe(controller.inputTarget)
  })

  it.each([
    [404, "Inconnu : #ZZZ-0000"],
    [429, "Trop de vérifications"],
    [500, "Échec"],
  ])("writes the refusal of an answer %i near the field and adds nobody", async (status, message) => {
    answer(status)
    await submit("#ZZZ-0000")

    expect(controller.errorTarget.textContent).toBe(message)
    expect(controller.inputTarget.getAttribute("aria-invalid")).toBe("true")
    expect(controller.inputTarget.value).toBe("#ZZZ-0000")
    expect(controller.rowTargets).toHaveLength(0)
  })
})

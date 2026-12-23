import { Controller } from "@hotwired/stimulus"
import { normalizeReadableId, pathWithGuests, refusalOf } from "guestList"

const CREATION_LINKS = "main a[href^='/parties/new']"

// Step « Joueurs » of the creation of a party: adds a person to the guest list
// after the server has looked the identifier up, removes one, and carries the
// list in the address and in the links of the other steps. Nothing is sent to
// anyone and nothing is written: the list leaves with the creation form.
export default class extends Controller {
  static targets = ["input", "error", "status", "list", "row", "template", "count", "empty", "full"]
  static values = { lookupUrl: String, own: String, max: Number, messages: Object }

  async add(event) {
    event.preventDefault()
    if (this.pending) return

    const readableId = normalizeReadableId(this.inputTarget.value)
    const refusal = refusalOf(readableId, { listed: this.listed, own: this.ownValue, max: this.maxValue })
    if (refusal) return this.refuse(refusal, readableId)

    this.pending = true
    try {
      await this.lookUp(readableId)
    } finally {
      this.pending = false
    }
  }

  remove(event) {
    const row = event.currentTarget.closest("[data-party-guests-target='row']")
    const pseudo = row.dataset.pseudo
    row.remove()
    this.clearError()
    this.refresh()
    this.announce("removed", { pseudo })
    this.inputTarget.focus()
  }

  clearError() {
    this.errorTarget.textContent = ""
    this.inputTarget.removeAttribute("aria-invalid")
  }

  async lookUp(readableId) {
    let response
    try {
      response = await fetch(`${this.lookupUrlValue}?${new URLSearchParams({ readable_id: readableId })}`,
        { headers: { Accept: "application/json" }, credentials: "same-origin" })
      if (response.ok) return this.append((await response.json()).account)
    } catch {
      return this.refuse("failed", readableId)
    }
    const reasons = { 404: "unknown", 429: "rate_limited" }
    this.refuse(reasons[response.status] ?? "failed", readableId)
  }

  // The row is a server-rendered template; the answer only fills text nodes.
  append({ pseudo, readable_id: readableId }) {
    const row = this.templateTarget.content.firstElementChild.cloneNode(true)
    row.dataset.pseudo = pseudo
    row.dataset.readableId = readableId
    row.querySelector(".ds-list-row__title").textContent = pseudo
    row.querySelector(".ds-list-row__detail").textContent = readableId
    row.querySelector("button").setAttribute("aria-label", this.message("remove", { pseudo }))
    this.listTarget.append(row)
    this.inputTarget.value = ""
    this.clearError()
    this.refresh()
    this.announce("added", { pseudo })
    this.inputTarget.focus()
  }

  refuse(key, readableId) {
    this.statusTarget.textContent = ""
    this.errorTarget.textContent = this.message(key, { readable_id: readableId })
    this.inputTarget.setAttribute("aria-invalid", "true")
    this.inputTarget.focus()
  }

  refresh() {
    const listed = this.listed
    this.countTarget.textContent = this.message("count", { count: listed.length })
    this.emptyTarget.hidden = listed.length > 0
    this.fullTarget.hidden = listed.length < this.maxValue
    document.querySelectorAll(CREATION_LINKS).forEach((link) => {
      link.setAttribute("href", pathWithGuests(link.getAttribute("href"), listed))
    })
    history.replaceState(history.state, "", pathWithGuests(location.pathname + location.search, listed))
  }

  announce(key, values) {
    this.statusTarget.textContent = `${this.message(key, values)} ${this.countTarget.textContent}`
  }

  message(key, values) {
    return this.messagesValue[key].replace(/%\{(\w+)\}/g, (_, name) => values[name])
  }

  get listed() {
    return this.rowTargets.map((row) => row.dataset.readableId)
  }
}

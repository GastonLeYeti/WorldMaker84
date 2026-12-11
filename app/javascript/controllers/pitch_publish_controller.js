import { Controller } from "@hotwired/stimulus"
import { Turbo } from "@hotwired/turbo-rails"

// Publication control of the pitch (game master's party tab). The first click
// only opens an inline confirmation (publication is final); confirming posts
// the form to the server, which alone decides. On success the block is
// replaced by the one the server renders for the new state, and a message is
// announced in the live region; a refusal is announced in the alert region.
export default class extends Controller {
  static targets = ["body", "status", "alert", "form", "opener", "confirm", "submit", "cancel"]
  static values = { refreshUrl: String, done: String, failed: String }

  ask() {
    this.alertTarget.textContent = ""
    this.openerTarget.hidden = true
    this.confirmTarget.hidden = false
    this.cancelTarget.focus()
  }

  cancel() {
    this.confirmTarget.hidden = true
    this.openerTarget.hidden = false
    this.openerTarget.focus()
  }

  escape(event) {
    if (event.key === "Escape" && !this.confirmTarget.hidden) this.cancel()
  }

  async submit(event) {
    event.preventDefault()
    this.alertTarget.textContent = ""
    this.submitTarget.disabled = true

    try {
      const response = await fetch(this.formTarget.action, {
        method: "POST",
        headers: { Accept: "application/json" },
        body: new FormData(this.formTarget),
        credentials: "same-origin"
      })
      if (response.ok) await this.published()
      else await this.refused(response)
    } catch {
      this.alertTarget.textContent = this.failedValue
    } finally {
      if (this.hasSubmitTarget) this.submitTarget.disabled = false
    }
  }

  async published() {
    const refreshed = await this.fetchBody()
    if (refreshed === null) return Turbo.visit(this.refreshUrlValue)

    this.bodyTarget.replaceChildren(...refreshed.childNodes)
    this.statusTarget.textContent = this.doneValue
    this.statusTarget.focus()
  }

  async refused(response) {
    const body = await response.json().catch(() => ({}))
    this.alertTarget.textContent = body.error || this.failedValue
    this.cancel()
  }

  // The body the server renders for the current state of the pitch.
  async fetchBody() {
    const response = await fetch(this.refreshUrlValue, { headers: { Accept: "text/html" }, credentials: "same-origin" })
    if (!response.ok) return null

    const page = new DOMParser().parseFromString(await response.text(), "text/html")
    return page.querySelector('[data-controller~="pitch-publish"] [data-pitch-publish-target="body"]')
  }
}

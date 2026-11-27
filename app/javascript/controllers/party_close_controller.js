import { Controller } from "@hotwired/stimulus"
import { Turbo } from "@hotwired/turbo-rails"

// Confirmation form of the closing of a party. It posts the form to the server
// (which alone decides: rights, status, exact name) and shows what comes back:
// a refusal is written in the live region of the popup (announced by assistive
// technologies) and the popup stays open with the focus back on the field; on
// success the user is taken to the dashboard, where the party is now archived.
export default class extends Controller {
  static targets = ["form", "input", "alert", "submit"]
  static values = { redirect: String, failed: String }

  async submit(event) {
    event.preventDefault()
    this.clearError()
    this.submitTarget.disabled = true

    try {
      const response = await fetch(this.formTarget.action, {
        method: "POST",
        headers: { Accept: "application/json" },
        body: new FormData(this.formTarget),
        credentials: "same-origin"
      })
      await this.handle(response)
    } catch {
      this.showError(this.failedValue)
    } finally {
      this.submitTarget.disabled = false
    }
  }

  async handle(response) {
    if (response.ok) return Turbo.visit(this.redirectValue)

    const body = await response.json().catch(() => ({}))
    this.showError(body.error || this.failedValue)
  }

  showError(message) {
    this.alertTarget.textContent = message
    this.inputTarget.setAttribute("aria-invalid", "true")
    this.inputTarget.focus()
  }

  // The popup was closed (cancel or Escape): nothing typed or shown survives.
  reset() {
    this.formTarget.reset()
    this.clearError()
  }

  clearError() {
    this.alertTarget.textContent = ""
    this.inputTarget.removeAttribute("aria-invalid")
  }
}

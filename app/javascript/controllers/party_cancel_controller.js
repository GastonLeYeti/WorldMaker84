import { Controller } from "@hotwired/stimulus"
import { Turbo } from "@hotwired/turbo-rails"

// Confirmation form of the cancellation of a party being generated. It posts
// the form to the server (which alone decides: rights, status) and shows what
// comes back: a refusal is written in the live region of the popup (announced
// by assistive technologies) and the popup stays open; on success the user is
// taken to the dashboard, where the success message is announced.
export default class extends Controller {
  static targets = ["form", "alert", "submit"]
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
    }
  }

  async handle(response) {
    if (response.ok) return Turbo.visit(this.redirectValue)

    const body = await response.json().catch(() => ({}))
    this.showError(body.error || this.failedValue)
  }

  // Only a failure re-enables the button: after a successful cancellation the
  // page is left, and a second submission must stay impossible meanwhile.
  showError(message) {
    this.submitTarget.disabled = false
    this.alertTarget.textContent = message
    this.submitTarget.focus()
  }

  // The popup was closed (dismiss or Escape): nothing shown survives.
  reset() {
    this.clearError()
  }

  clearError() {
    this.alertTarget.textContent = ""
  }
}

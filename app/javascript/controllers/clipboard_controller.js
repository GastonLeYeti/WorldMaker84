import { Controller } from "@hotwired/stimulus"

// Copy button of a text (the readable identifier of the profile). The button
// is rendered `hidden`: it only appears when this controller runs and the
// browser offers the clipboard API, so it is never a dead control. The result
// is written in the status region (role="status"), which assistive technologies
// announce, and cleared after a few seconds.
export default class extends Controller {
  static targets = ["button", "status"]
  static values = { text: String, copied: String, failed: String }

  connect() {
    if (navigator.clipboard) this.buttonTarget.hidden = false
  }

  disconnect() {
    clearTimeout(this.timer)
  }

  async copy() {
    try {
      await navigator.clipboard.writeText(this.textValue)
      this.announce(this.copiedValue)
    } catch {
      this.announce(this.failedValue)
    }
  }

  announce(message) {
    this.statusTarget.textContent = message
    clearTimeout(this.timer)
    this.timer = setTimeout(() => { this.statusTarget.textContent = "" }, 4000)
  }
}

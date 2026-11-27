import { Controller } from "@hotwired/stimulus"

// Show / hide button of a password field. The button is rendered `hidden`: it
// only appears when this controller runs, so that it is never a dead control.
// The password is hidden again when the page leaves (Turbo cache).
export default class extends Controller {
  connect() {
    this.element.hidden = false
  }

  disconnect() {
    this.conceal()
  }

  toggle() {
    const reveal = this.input.type === "password"
    this.input.type = reveal ? "text" : "password"
    this.element.setAttribute("aria-pressed", String(reveal))
  }

  conceal() {
    if (this.input) this.input.type = "password"
    this.element.setAttribute("aria-pressed", "false")
  }

  get input() {
    return this.element.closest(".ds-field__control")?.querySelector("input")
  }
}

import { Controller } from "@hotwired/stimulus"

// Switches between the compact list and the carousel of the sheets and
// remembers the choice in the browser (localStorage), never on the server.
// The list is shown until a choice is made, and when storage is unavailable.
export default class extends Controller {
  static targets = ["panel"]
  static values = { default: String, storageKey: String }

  connect() {
    this.show(this.stored() || this.defaultValue)
  }

  choose(event) {
    const view = event.detail.value
    this.show(view)
    this.store(view)
  }

  show(view) {
    this.panelTargets.forEach((panel) => {
      panel.hidden = panel.dataset.view !== view
    })
    const segments = this.element.querySelectorAll("[aria-pressed]")
    segments.forEach((segment) => segment.setAttribute("aria-pressed", String(segment.dataset.value === view)))
    const group = this.element.querySelector("[data-controller~='segmented']")
    if (group) this.application.getControllerForElementAndIdentifier(group, "segmented")?.place()
  }

  stored() {
    try {
      const value = window.localStorage.getItem(this.storageKeyValue)
      return this.panelTargets.some((panel) => panel.dataset.view === value) ? value : null
    } catch {
      return null
    }
  }

  store(view) {
    try {
      window.localStorage.setItem(this.storageKeyValue, view)
    } catch {
      // Storage refused (private mode): the choice simply is not remembered.
    }
  }
}

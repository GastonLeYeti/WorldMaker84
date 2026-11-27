import { Controller } from "@hotwired/stimulus"

// Keeps keyboard focus when the creation screen is re-rendered by the server
// (a choice re-requests the page, Turbo replaces the frame). Presentation
// only: it computes nothing, the preview comes from the server.
export default class extends Controller {
  static targets = ["heading"]

  // Remembers which control was pressed (its data-focus-key), if any.
  remember(event) {
    this.pressedKey = event.submitter?.dataset.focusKey
  }

  // After a frame render the focused control no longer exists: focus goes to
  // the pressed control again (its twin when it is now disabled, e.g. « + »
  // once the six points are spread), else the chosen card, else the heading.
  restoreFocus() {
    if (document.activeElement && document.activeElement !== document.body) return

    const target = this.pressedControl() || this.element.querySelector("[aria-pressed='true']") ||
      (this.hasHeadingTarget ? this.headingTarget : null)
    this.pressedKey = null
    target?.focus({ preventScroll: true })
  }

  pressedControl() {
    if (!this.pressedKey) return null

    const [key, direction] = this.pressedKey.split("-")
    const twin = direction === "add" ? "remove" : "add"
    return [direction, twin].map((d) => this.element.querySelector(`[data-focus-key='${key}-${d}']:not(:disabled)`)).find(Boolean)
  }
}

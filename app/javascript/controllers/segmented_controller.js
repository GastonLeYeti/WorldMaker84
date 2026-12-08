import { Controller } from "@hotwired/stimulus"

// Moves the selection of a segmented control (aria-pressed on one segment) and
// slides the pill (indicator target) under the active segment. Pure
// presentation: the meaning of a selection is decided server-side.
//
// The pill is placed without animation on connect and on every resize; only a
// selection made by the user animates (see data-segmented-animate in CSS,
// which prefers-reduced-motion switches off).
export default class extends Controller {
  static targets = ["indicator"]

  connect() {
    this.resizeObserver = new ResizeObserver(() => this.placeWithoutAnimation())
    this.resizeObserver.observe(this.element)
  }

  disconnect() {
    this.resizeObserver?.disconnect()
    this.resizeObserver = null
  }

  select(event) {
    const chosen = event.currentTarget
    this.segments.forEach((segment) => {
      segment.setAttribute("aria-pressed", String(segment === chosen))
    })
    this.place()
    this.dispatch("change", { detail: { value: chosen.dataset.value } })
  }

  get segments() {
    return this.element.querySelectorAll("[aria-pressed]")
  }

  get activeSegment() {
    return this.element.querySelector("[aria-pressed='true']")
  }

  // Places the pill, with the slide when the control is already displayed.
  place() {
    const active = this.activeSegment
    if (!this.hasIndicatorTarget || !active || active.offsetWidth === 0) return

    this.element.style.setProperty("--segmented-x", `${active.offsetLeft}px`)
    this.element.style.setProperty("--segmented-width", `${active.offsetWidth}px`)
    this.element.setAttribute("data-segmented-ready", "")
  }

  // First placement and resizes: the pill jumps, then the slide is armed.
  placeWithoutAnimation() {
    this.element.removeAttribute("data-segmented-animate")
    this.place()
    requestAnimationFrame(() => {
      if (this.element.hasAttribute("data-segmented-ready")) {
        this.element.setAttribute("data-segmented-animate", "")
      }
    })
  }
}

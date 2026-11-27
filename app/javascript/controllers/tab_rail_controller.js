import { Controller } from "@hotwired/stimulus"

// Keeps the rail (outside the content frame) in step with the tab that was just
// opened inside the frame: aria-current moves to the tab whose link points at
// the frame's address. Pure presentation: the server decides which pages exist
// and who may open them, and renders the right active tab on a full load.
export default class extends Controller {
  follow(event) {
    const frame = event.target
    if (!(frame instanceof HTMLElement) || !frame.src) return

    const opened = new URL(frame.src, window.location.href).pathname
    this.element.querySelectorAll("a[data-tab-key]").forEach((tab) => {
      const isOpened = new URL(tab.href, window.location.href).pathname === opened
      tab.classList.toggle("ds-tab-rail__tab--active", isOpened)
      if (isOpened) tab.setAttribute("aria-current", "page")
      else tab.removeAttribute("aria-current")
    })
  }
}

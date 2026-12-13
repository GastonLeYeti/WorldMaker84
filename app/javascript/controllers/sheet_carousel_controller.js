import { Controller } from "@hotwired/stimulus"

// Scrolls the strip of sheets by one slide. Presentation only.
export default class extends Controller {
  static targets = ["strip"]

  previous() {
    this.scrollBySlide(-1)
  }

  next() {
    this.scrollBySlide(1)
  }

  scrollBySlide(direction) {
    const slide = this.stripTarget.querySelector(".ds-sheet-carousel__slide")
    const step = slide ? slide.getBoundingClientRect().width : this.stripTarget.clientWidth
    const smooth = !window.matchMedia("(prefers-reduced-motion: reduce)").matches
    this.stripTarget.scrollBy({ left: direction * step, behavior: smooth ? "smooth" : "auto" })
  }
}

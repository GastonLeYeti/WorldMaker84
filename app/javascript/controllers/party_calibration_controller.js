import { Controller } from "@hotwired/stimulus"

// Step « Calibrage » of the creation of a party: keeps the size field in step
// with the segmented control, disables the number of a section whose « all »
// switch is on, and mirrors the entries in the summary. Presentation only: the
// server validates every entry and computes the number of NPCs of each size.
export default class extends Controller {
  static targets = ["name", "size", "count", "all"]

  connect() {
    this.refresh()
  }

  // The segmented control announces the chosen size.
  size(event) {
    this.sizeTarget.value = event.detail.value
    this.refresh()
  }

  refresh() {
    this.allTargets.forEach((toggle) => {
      const count = this.countFor(toggle.dataset.section)
      if (count) count.disabled = toggle.checked
    })
    this.write("name", this.nameTarget.value.trim())
    this.writeSize()
    this.allTargets.forEach((toggle) => this.writeDraw(toggle.dataset.section, toggle.checked))
  }

  countFor(section) {
    return this.countTargets.find((count) => count.dataset.section === section)
  }

  writeSize() {
    const output = this.output("size")
    if (!output) return

    const labels = JSON.parse(output.dataset.labels)
    output.textContent = labels[this.sizeTarget.value] ?? output.textContent
  }

  writeDraw(section, all) {
    const output = this.output(section)
    if (!output) return

    output.textContent = all ? output.dataset.all : this.countFor(section).value
  }

  write(key, value) {
    const output = this.output(key)
    if (output) output.textContent = value || output.dataset.empty
  }

  // The summary lives beside the form, outside of this controller's element.
  output(key) {
    return document.querySelector(`[data-party-calibration-output="${key}"]`)
  }
}

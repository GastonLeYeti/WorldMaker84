import { Controller } from "@hotwired/stimulus"
import { readableIdPreview } from "readableIdPreview"

// Live preview of the readable identifier while the pseudo is typed.
// Display only: no request is made and nothing is submitted; the server
// attributes the identifier at sign-up. An empty pseudo shows the placeholder
// (« #???-???? »).
export default class extends Controller {
  static targets = ["pseudo", "preview"]
  static values = { placeholder: String }

  connect() {
    this.update()
  }

  update() {
    const pseudo = this.pseudoTarget.value.trim()
    const text = pseudo === "" ? this.placeholderValue : readableIdPreview(pseudo)
    if (this.previewTarget.textContent !== text) this.previewTarget.textContent = text
  }
}

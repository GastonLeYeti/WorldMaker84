import { Controller } from "@hotwired/stimulus"

// Opens and closes a native modal <dialog>. The browser traps the focus inside
// the open dialog, makes the rest of the page inert and closes it on Escape;
// this controller opens it from its button, closes it from a cancel button (a click
// outside never closes it: a typed name must not be lost by accident), and always gives the focus back to the button that
// opened it (whatever the way it was closed).
export default class extends Controller {
  static targets = ["dialog", "opener"]

  open() {
    if (!this.dialogTarget.open) this.dialogTarget.showModal()
  }

  close() {
    this.dialogTarget.close()
  }

  restoreFocus() {
    if (this.hasOpenerTarget) this.openerTarget.focus()
  }
}

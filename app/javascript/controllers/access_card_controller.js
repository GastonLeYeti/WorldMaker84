import { Controller } from "@hotwired/stimulus"

// Behaviour of the access card (tabs and steps). Presentation only: the card
// is complete and usable without this controller (the Devise routes render
// each step on its own); the server still decides everything.
//
// - Tabs: roving tabindex, arrow keys / Home / End, and a pill that slides
//   under the selected tab (same motion as the Segmented control).
// - Steps: the « mot de passe oublié » and « retour à la connexion » links
//   swap the visible step without leaving the page; the height of the card
//   eases to the new step. A link with a modifier key, or to a step that is
//   not in the page, keeps its normal navigation.
//
// Every animation uses the motion tokens and is skipped under
// prefers-reduced-motion.
export default class extends Controller {
  static targets = ["tablist", "tab", "indicator", "panel", "step", "messages", "panels"]

  connect() {
    this.resizeObserver = new ResizeObserver(() => this.placeWithoutAnimation())
    this.resizeObserver.observe(this.tablistTarget)
  }

  disconnect() {
    this.resizeObserver?.disconnect()
    this.resizeObserver = null
  }

  // ---- Tabs ---------------------------------------------------------------

  selectTab(event) {
    this.activate(event.currentTarget)
  }

  navigate(event) {
    const tabs = this.tabTargets
    const index = tabs.indexOf(document.activeElement)
    if (index === -1) return

    const target = {
      ArrowRight: tabs[(index + 1) % tabs.length],
      ArrowLeft: tabs[(index - 1 + tabs.length) % tabs.length],
      Home: tabs[0],
      End: tabs[tabs.length - 1],
    }[event.key]
    if (!target) return

    event.preventDefault()
    target.focus()
    this.activate(target)
  }

  activate(chosen) {
    this.tabTargets.forEach((tab) => {
      const selected = tab === chosen
      tab.setAttribute("aria-selected", String(selected))
      tab.tabIndex = selected ? 0 : -1
    })
    this.panelTargets.forEach((panel) => {
      panel.hidden = panel.id !== chosen.getAttribute("aria-controls")
    })
    this.showMainStep(chosen)
    this.hideMessages()
    this.place()
  }

  // A tab always opens on its main step (the step named like the tab, else the
  // first of its panel), whichever step the page was rendered or left on.
  showMainStep(tab) {
    const panel = this.panelTargets.find((candidate) => candidate.id === tab.getAttribute("aria-controls"))
    const steps = this.stepTargets.filter((step) => panel?.contains(step))
    const main = steps.find((step) => step.dataset.step === tab.dataset.tabKey) || steps[0]
    this.stepTargets.forEach((step) => { step.hidden = step !== main })
    if (main) this.enter(main)
  }

  get activeTab() {
    return this.tabTargets.find((tab) => tab.getAttribute("aria-selected") === "true")
  }

  // Places the pill, with the slide when the strip is already displayed.
  place() {
    const active = this.activeTab
    if (!this.hasIndicatorTarget || !active || active.offsetWidth === 0) return

    this.tablistTarget.style.setProperty("--tabs-x", `${active.offsetLeft}px`)
    this.tablistTarget.style.setProperty("--tabs-width", `${active.offsetWidth}px`)
    this.tablistTarget.setAttribute("data-ready", "")
  }

  // First placement and resizes: the pill jumps, then the slide is armed.
  placeWithoutAnimation() {
    this.tablistTarget.removeAttribute("data-animate")
    this.place()
    requestAnimationFrame(() => {
      if (this.tablistTarget.hasAttribute("data-ready")) this.tablistTarget.setAttribute("data-animate", "")
    })
  }

  // ---- Steps --------------------------------------------------------------

  showStep(event) {
    if (event.metaKey || event.ctrlKey || event.shiftKey || event.altKey || event.button > 0) return

    const next = this.stepTargets.find((step) => step.dataset.step === event.params.step)
    if (!next) return

    event.preventDefault()
    this.swapTo(next)
  }

  swapTo(next) {
    const current = this.stepTargets.find((step) => !step.hidden)
    if (current === next) return

    const from = this.panelsTarget.offsetHeight
    this.hideMessages()
    if (current) current.hidden = true
    next.hidden = false
    this.enter(next)
    this.easeHeight(from)
    next.querySelector("input:not([type=hidden])")?.focus()
  }

  // The messages belong to the request that rendered the page, not to the step
  // the visitor just moved to.
  hideMessages() {
    if (this.hasMessagesTarget) this.messagesTarget.replaceChildren()
  }

  enter(step) {
    step.setAttribute("data-entering", "")
    const done = () => step.removeAttribute("data-entering")
    step.addEventListener("animationend", done, { once: true })
    setTimeout(done, this.duration + 50)
  }

  // The card grows or shrinks to the new step instead of jumping.
  easeHeight(from) {
    const panels = this.panelsTarget
    const to = panels.offsetHeight
    if (this.reducedMotion || from === to || from === 0) return

    panels.style.overflow = "hidden"
    const animation = panels.animate([ { height: `${from}px` }, { height: `${to}px` } ], {
      duration: this.duration,
      easing: this.easing,
    })
    animation.onfinish = animation.oncancel = () => panels.style.removeProperty("overflow")
  }

  get reducedMotion() {
    return window.matchMedia("(prefers-reduced-motion: reduce)").matches
  }

  // --motion-duration, read from the tokens ("200ms" or "0.2s").
  get duration() {
    const raw = getComputedStyle(this.element).getPropertyValue("--motion-duration").trim()
    const value = parseFloat(raw)
    if (Number.isNaN(value)) return 200
    return raw.endsWith("ms") ? value : value * 1000
  }

  get easing() {
    return getComputedStyle(this.element).getPropertyValue("--motion-ease").trim() || "ease"
  }
}

// Drives the real access card Stimulus controller over a page rendered by the
// server, inside jsdom, for the request specs of the access card (Trello
// nMOwewLL). Reads { html, stimulus, controller, actions } as JSON on stdin and
// prints one JSON snapshot per "snapshot" action.
//
// Visibility follows the `hidden` attribute (the element or an ancestor), the
// only mechanism the card uses to hide a panel or a step; jsdom computes no
// layout.
import { readFileSync, writeFileSync, mkdtempSync } from "node:fs"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { pathToFileURL } from "node:url"
import { JSDOM } from "jsdom"

const input = JSON.parse(readFileSync(0, "utf8"))
const dom = new JSDOM(input.html, { pretendToBeVisual: true })
const { window } = dom

// Exposes the jsdom window as the global environment Stimulus expects.
function installGlobals() {
  const names = [
    "window", "document", "Element", "HTMLElement", "Node", "MutationObserver", "Event", "KeyboardEvent",
    "MouseEvent", "CustomEvent", "getComputedStyle", "requestAnimationFrame", "cancelAnimationFrame",
  ]
  names.forEach((name) => {
    globalThis[name] = name === "window" ? window : window[name]
  })
  window.ResizeObserver = globalThis.ResizeObserver = class { observe() {} unobserve() {} disconnect() {} }
  window.matchMedia ||= () => ({ matches: true, addEventListener() {}, removeEventListener() {} })
}

// Imports the controller with its bare Stimulus specifier pointed at the gem file.
async function loadController() {
  const source = readFileSync(input.controller, "utf8")
    .replaceAll('"@hotwired/stimulus"', JSON.stringify(pathToFileURL(input.stimulus).href))
  const file = join(mkdtempSync(join(tmpdir(), "wm84-access-card-")), "access_card_controller.mjs")
  writeFileSync(file, source)
  return (await import(pathToFileURL(file).href)).default
}

const settle = () => new Promise((resolve) => setTimeout(resolve, 20))

function isHidden(node) {
  for (let current = node; current && current.nodeType === 1; current = current.parentElement) {
    if (current.hasAttribute("hidden")) return true
  }
  return false
}

const card = () => window.document.querySelector("[data-access-card]")

function describe(node) {
  return {
    tag: node.tagName.toLowerCase(), id: node.id || null, name: node.getAttribute("name"),
    type: node.getAttribute("type"), role: node.getAttribute("role"), text: node.textContent.replace(/\s+/g, " ").trim().slice(0, 80),
    form_action: node.closest("form")?.getAttribute("action") || null,
  }
}

// Focusable elements in sequential navigation order (document order, tabindex >= 0).
function tabSequence() {
  const selector = "a[href], button, input, select, textarea, [tabindex]"
  return [ ...window.document.querySelectorAll(selector) ]
    .filter((node) => !node.disabled && node.tabIndex >= 0 && !isHidden(node))
    .filter((node) => !(node.tagName === "INPUT" && node.type === "hidden"))
    .map(describe)
}

function snapshot(label) {
  const root = card()
  return {
    label,
    tabs: [ ...root.querySelectorAll("[role=tab]") ].map((tab) => ({
      key: tab.dataset.tabKey, selected: tab.getAttribute("aria-selected"), tabindex: tab.tabIndex,
      controls: tab.getAttribute("aria-controls"),
    })),
    panels: [ ...root.querySelectorAll("[role=tabpanel]") ].map((panel) => ({
      id: panel.id, hidden: panel.hasAttribute("hidden"),
      visible_steps: [ ...panel.querySelectorAll("[data-step]") ].filter((step) => !isHidden(step)).map((step) => step.dataset.step),
    })),
    visible_inputs: [ ...root.querySelectorAll("input:not([type=hidden])") ].filter((node) => !isHidden(node)).map(describe),
    visible_submits: [ ...root.querySelectorAll("button[type=submit], input[type=submit]") ].filter((node) => !isHidden(node)).map(describe),
    active_element: window.document.activeElement ? describe(window.document.activeElement) : null,
    tab_sequence: tabSequence(),
  }
}

const tabFor = (key) => card().querySelector(`[role=tab][data-tab-key="${key}"]`)

async function perform(action, results) {
  const [ verb, argument ] = action.split(":")
  if (verb === "click") tabFor(argument).click()
  if (verb === "focus") tabFor(argument).focus()
  if (verb === "key") {
    const target = window.document.activeElement || window.document.body
    target.dispatchEvent(new window.KeyboardEvent("keydown", { key: argument, bubbles: true, cancelable: true }))
  }
  if (verb === "snapshot") results.push(snapshot(argument || null))
  await settle()
}

installGlobals()
const { Application } = await import(pathToFileURL(input.stimulus).href)
const application = Application.start()
application.register("access-card", await loadController())
await settle()

const results = []
for (const action of input.actions) await perform(action, results)
application.stop()
process.stdout.write(JSON.stringify(results))
process.exit(0)

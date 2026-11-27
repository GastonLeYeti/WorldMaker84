// Acceptance (Trello FzNpkiXM "Pastille glissante du sélecteur segmenté"),
// React side. The server-rendered SegmentedComponent and its Stimulus
// controller (app/javascript/controllers/segmented_controller.js) already
// slide a pill; the React Segmented (app/frontend/components/Segmented.jsx)
// must follow the same contract, so that the stylesheet
// (app/assets/stylesheets/components.css, `.ds-segmented` block) serves both.
//
// Contract asked of the developer:
// - the group (role "group", class `ds-segmented`) holds exactly one pill:
//   an element of class `ds-segmented__indicator`, `aria-hidden="true"`,
//   empty, never focusable, never a button and never carrying aria-pressed;
// - the segments stay real <button type="button" aria-pressed>, with the
//   same accessible names, group name and description as before;
// - once the active segment can be measured (offsetLeft / offsetWidth, or
//   getBoundingClientRect relative to the group: both are stubbed alike
//   here), the group gets the CSS custom properties `--segmented-x` and
//   `--segmented-width` (in px, set through the CSSOM, e.g.
//   `element.style.setProperty`) equal to the left offset and the width of
//   the segment having aria-pressed="true", and the attribute
//   `data-segmented-ready` (which shows the pill and removes the fallback
//   pill of the active segment). Before any measurement (width 0, as in
//   jsdom without layout) neither the attribute nor the properties are set:
//   the active segment keeps its own background (CSS fallback);
// - the slide is armed by the attribute `data-segmented-animate` on the
//   group after a user's change; prefers-reduced-motion switches every
//   transition of the pill off in CSS (a component may also never arm it);
// - the component works without ResizeObserver (jsdom has none; guard it as
//   MapIsland.jsx does) and writes no style attribute other than these two
//   custom properties on the group.
//
// Why CSSOM custom properties are allowed: the CSP of the project
// (config/initializers/content_security_policy.rb: style-src 'self' + nonce,
// no 'unsafe-inline') blocks style attributes parsed from markup and
// setAttribute("style"), not CSSOM writes; the server markup stays free of
// any style attribute (spec/components/segmented_indicator_spec.rb). The
// properties carry measured geometry only, never a colour or a duration:
// visual values still come from the tokens only.
import { readFileSync } from "node:fs"
import { join } from "node:path"
import { useState } from "react"
import { act, fireEvent, render, screen, waitFor, within } from "@testing-library/react"
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest"
import Segmented from "./Segmented"


// Read from disk: Vitest empties CSS imports, even with ?raw.
const COMPONENT_SOURCE = readFileSync(join(import.meta.dirname, "Segmented.jsx"), "utf8")
const STYLESHEET = readFileSync(join(import.meta.dirname, "../../assets/stylesheets/components.css"), "utf8")

const OPTIONS = [
  ["small", "Petite"],
  ["medium", "Moyenne carte"],
  ["large", "Très grande carte"],
]

// Stubbed layout: segments of different widths in a padded track.
const TRACK_PADDING = 4
const GAP = 4
const WIDTHS = { Petite: 70, "Moyenne carte": 118, "Très grande carte": 156 }

function segmentBox(button) {
  const segments = [...button.parentElement.querySelectorAll(".ds-segmented__segment")]
  let left = TRACK_PADDING
  for (const segment of segments) {
    if (segment === button) break
    left += WIDTHS[segment.textContent.trim()] + GAP
  }
  return { left, width: WIDTHS[button.textContent.trim()] }
}

const isSegment = (element) => element.classList?.contains("ds-segmented__segment")
const isGroup = (element) => element.classList?.contains("ds-segmented")

const originals = {}
let layoutStubbed = false
const LAYOUT_PROPS = ["offsetLeft", "offsetWidth", "offsetHeight", "clientWidth"]

function stubLayout() {
  if (layoutStubbed) return
  layoutStubbed = true
  for (const prop of LAYOUT_PROPS) {
    originals[prop] = Object.getOwnPropertyDescriptor(HTMLElement.prototype, prop)
  }
  originals.getBoundingClientRect = Element.prototype.getBoundingClientRect
  const groupWidth = () => TRACK_PADDING * 2 + Object.values(WIDTHS).reduce((sum, w) => sum + w, 0) + GAP * 2

  Object.defineProperty(HTMLElement.prototype, "offsetLeft", {
    configurable: true,
    get() {
      return isSegment(this) ? segmentBox(this).left : 0
    },
  })
  Object.defineProperty(HTMLElement.prototype, "offsetWidth", {
    configurable: true,
    get() {
      if (isSegment(this)) return segmentBox(this).width
      return isGroup(this) ? groupWidth() : 0
    },
  })
  for (const prop of ["offsetHeight", "clientWidth"]) {
    Object.defineProperty(HTMLElement.prototype, prop, {
      configurable: true,
      get() {
        if (isSegment(this)) return prop === "offsetHeight" ? 44 : segmentBox(this).width
        return isGroup(this) ? (prop === "offsetHeight" ? 52 : groupWidth()) : 0
      },
    })
  }
  Element.prototype.getBoundingClientRect = function getBoundingClientRect() {
    if (isSegment(this)) {
      const { left, width } = segmentBox(this)
      return DOMRect.fromRect({ x: left, y: TRACK_PADDING, width, height: 44 })
    }
    if (isGroup(this)) return DOMRect.fromRect({ x: 0, y: 0, width: groupWidth(), height: 52 })
    return DOMRect.fromRect({ x: 0, y: 0, width: 0, height: 0 })
  }
}

function restoreLayout() {
  if (!layoutStubbed) return
  layoutStubbed = false
  for (const prop of LAYOUT_PROPS) {
    if (originals[prop]) Object.defineProperty(HTMLElement.prototype, prop, originals[prop])
    else delete HTMLElement.prototype[prop]
    delete originals[prop]
  }
  if (originals.getBoundingClientRect) Element.prototype.getBoundingClientRect = originals.getBoundingClientRect
}

function stubReducedMotion(reduce) {
  window.matchMedia = vi.fn((query) => ({
    matches: reduce && query.includes("prefers-reduced-motion") && query.includes("reduce"),
    media: query,
    onchange: null,
    addListener: vi.fn(),
    removeListener: vi.fn(),
    addEventListener: vi.fn(),
    removeEventListener: vi.fn(),
    dispatchEvent: vi.fn(),
  }))
}

// A parent owning the value, as MapGeneration does.
function Harness({ initial = "small", options = OPTIONS }) {
  const [value, setValue] = useState(initial)
  return (
    <>
      <span id="segmented-label">Dimensions</span>
      <span id="segmented-hint">trois tailles</span>
      <Segmented
        labelledBy="segmented-label"
        describedBy="segmented-hint"
        options={options}
        value={value}
        onChange={setValue}
      />
    </>
  )
}

const mount = (props = {}) => render(<Harness {...props} />)
const group = () => screen.getByRole("group", { name: "Dimensions" })
const segment = (name) => within(group()).getByRole("button", { name })
const indicators = () => group().querySelectorAll(".ds-segmented__indicator")

function requireIndicator() {
  const found = indicators()
  expect(found.length, "the group must hold exactly one .ds-segmented__indicator").toBe(1)
  return found[0]
}

const px = (name) => group().style.getPropertyValue(name).trim()

function expectPillUnder(name) {
  requireIndicator()
  const active = within(group()).getByRole("button", { pressed: true })
  expect(active.textContent.trim()).toBe(name)
  const { left, width } = segmentBox(active)
  expect(group().hasAttribute("data-segmented-ready"), "data-segmented-ready on the group").toBe(true)
  expect(px("--segmented-x")).toMatch(/px$/)
  expect(px("--segmented-width")).toMatch(/px$/)
  expect(parseFloat(px("--segmented-x"))).toBe(left)
  expect(parseFloat(px("--segmented-width"))).toBe(width)
}

async function clickSegment(name) {
  await act(async () => {
    fireEvent.click(segment(name))
  })
}

// What a browser does with a focused <button>: Enter activates on keydown,
// Space on keyup, unless a handler prevents the default action.
async function pressKey(name, key) {
  const target = segment(name)
  await act(async () => {
    target.focus()
    const keydownKept = fireEvent.keyDown(target, { key, code: key === " " ? "Space" : key })
    const keyupKept = fireEvent.keyUp(target, { key, code: key === " " ? "Space" : key })
    if (key === "Enter" ? keydownKept : keydownKept && keyupKept) fireEvent.click(target)
  })
}

// CSS rules of the .ds-segmented block, comments stripped:
// [{ selector, body, reducedMotion }], reducedMotion telling whether the rule
// sits in a @media (prefers-reduced-motion: reduce) block.
function segmentedRules() {
  const css = STYLESHEET.replace(/\/\*[\s\S]*?\*\//g, "")
  const reducedRanges = []
  const mediaRegex = /@media\s*\(\s*prefers-reduced-motion\s*:\s*reduce\s*\)\s*\{/g
  let media
  while ((media = mediaRegex.exec(css)) !== null) {
    let depth = 1
    let index = mediaRegex.lastIndex
    while (depth > 0 && index < css.length) {
      if (css[index] === "{") depth += 1
      if (css[index] === "}") depth -= 1
      index += 1
    }
    reducedRanges.push([media.index, index])
  }
  const rules = []
  const ruleRegex = /([^{}]+)\{([^{}]*)\}/g
  let match
  while ((match = ruleRegex.exec(css)) !== null) {
    const selector = match[1].trim().replace(/\s+/g, " ")
    if (!selector.includes("ds-segmented") || selector.startsWith("@")) continue
    const reducedMotion = reducedRanges.some(([start, end]) => match.index > start && match.index < end)
    rules.push({ selector, body: match[2], reducedMotion })
  }
  return rules
}

const selectorsOf = (rule) => rule.selector.split(",").map((part) => part.trim())

const declares = (body, property) => new RegExp(`(^|;|\\s)${property}\\s*:`).test(body)
const valueOf = (body, property) => body.match(new RegExp(`(?:^|;|\\s)${property}\\s*:\\s*([^;]+)`))?.[1].trim()

beforeEach(() => {
  stubReducedMotion(false)
})

afterEach(() => {
  restoreLayout()
})

describe("criterion 1: Étant donné un MJ avec « réduire les animations » activé / Quand il choisit une autre option du sélecteur / Alors la pastille change de position sans transition ni animation (durée nulle, aucune propriété animée)", () => {
  it("places the pill under the newly chosen option at once under prefers-reduced-motion", async () => {
    stubReducedMotion(true)
    stubLayout()
    mount()

    await clickSegment("Très grande carte")

    expectPillUnder("Très grande carte")
  })

  it("switches every transition of the pill and of the segments off under prefers-reduced-motion, and animates nothing", () => {
    const rules = segmentedRules()
    const animated = rules.filter(
      (rule) => !rule.reducedMotion && (declares(rule.body, "transition") || declares(rule.body, "animation")),
    )
    const reduced = rules.filter((rule) => rule.reducedMotion)

    expect(rules.some((rule) => /animation/.test(rule.body) && !rule.reducedMotion)).toBe(false)
    for (const rule of animated) {
      for (const selector of selectorsOf(rule)) {
        const neutralized = reduced.some(
          (candidate) =>
            selectorsOf(candidate).includes(selector) &&
            /^(none|0s?)$/.test(valueOf(candidate.body, "transition") || ""),
        )
        expect(neutralized, `${selector} keeps a transition under prefers-reduced-motion`).toBe(true)
      }
    }
  })
})

describe("criterion 2: Étant donné un sélecteur avec une option active / Quand le MJ change d'option à la souris / Alors la pastille se place exactement sous l'option ayant aria-pressed=\"true\" (même position, même largeur) et une seule pastille est visible", () => {
  it("places the pill under the active option once the control is measured", () => {
    stubLayout()
    mount({ initial: "medium" })

    expectPillUnder("Moyenne carte")
  })

  it("moves the pill under the clicked option, with its position and its width", async () => {
    stubLayout()
    mount()

    await clickSegment("Moyenne carte")
    expectPillUnder("Moyenne carte")

    await clickSegment("Très grande carte")
    expectPillUnder("Très grande carte")

    await clickSegment("Petite")
    expectPillUnder("Petite")
  })

  it("arms the slide after a change made by the user (the pill glides, it does not jump)", async () => {
    stubLayout()
    mount()

    await clickSegment("Très grande carte")

    await waitFor(() => expect(group().hasAttribute("data-segmented-animate")).toBe(true))
  })

  it("slides the pill through transform and width with the motion tokens", () => {
    const rules = segmentedRules().filter((rule) => !rule.reducedMotion && rule.selector.includes("ds-segmented__indicator"))
    const transitions = rules.map((rule) => valueOf(rule.body, "transition")).filter(Boolean)

    expect(transitions.join(" ")).toMatch(/transform\s+var\(--motion-duration\)\s+var\(--motion-ease\)/)
    expect(transitions.join(" ")).toMatch(/width\s+var\(--motion-duration\)\s+var\(--motion-ease\)/)
    expect(rules.some((rule) => /var\(--segmented-x/.test(valueOf(rule.body, "transform") || ""))).toBe(true)
    expect(rules.some((rule) => /var\(--segmented-width/.test(valueOf(rule.body, "width") || ""))).toBe(true)
  })

  it("keeps a single pill: one indicator whatever the number of options, the active segment drawing no pill of its own", async () => {
    for (const count of [2, 3]) {
      stubLayout()
      const view = mount({ options: OPTIONS.slice(0, count) })
      await clickSegment("Moyenne carte")

      requireIndicator()
      expect(group().hasAttribute("data-segmented-ready")).toBe(true)
      for (const button of within(group()).getAllByRole("button")) {
        expect(button.querySelector(".ds-segmented__indicator")).toBeNull()
        expect(button.hasAttribute("style")).toBe(false)
      }
      view.unmount()
      restoreLayout()
    }

    const fallback = segmentedRules().find((rule) =>
      rule.selector.includes(':not([data-segmented-ready]) .ds-segmented__segment[aria-pressed="true"]'),
    )
    expect(fallback, "the own pill of the active segment must be limited to the unmeasured state").toBeTruthy()
  })
})

describe("criterion 3: Étant donné le même sélecteur / Quand le MJ change d'option au clavier (Tab puis Entrée ou Espace) / Alors la pastille suit la même option, avec le même résultat qu'au clic", () => {
  it("moves the pill under the option activated with Enter", async () => {
    stubLayout()
    mount()

    await pressKey("Moyenne carte", "Enter")

    expect(segment("Moyenne carte").getAttribute("aria-pressed")).toBe("true")
    expectPillUnder("Moyenne carte")
  })

  it("moves the pill under the option activated with Space", async () => {
    stubLayout()
    mount()

    await pressKey("Très grande carte", " ")

    expect(segment("Très grande carte").getAttribute("aria-pressed")).toBe("true")
    expectPillUnder("Très grande carte")
  })

  it("gives the same pill with the keyboard as with the mouse", async () => {
    stubLayout()
    const view = mount()
    await clickSegment("Très grande carte")
    const byMouse = [px("--segmented-x"), px("--segmented-width")]
    view.unmount()

    mount()
    await pressKey("Très grande carte", "Enter")

    expect(byMouse.every((value) => value !== "")).toBe(true)
    expect([px("--segmented-x"), px("--segmented-width")]).toEqual(byMouse)
  })
})

describe("criterion 4: Étant donné un MJ qui navigue au clavier / Quand il parcourt le sélecteur / Alors les boutons restent atteignables dans l'ordre de tabulation, la pastille n'ajoute ni focus ni texte lu par un lecteur d'écran, et les noms accessibles et aria-pressed sont identiques à la version actuelle", () => {
  it("keeps the buttons as the only focusable elements of the group, in the order of the options", () => {
    stubLayout()
    mount()

    const focusable = [...group().querySelectorAll("button, a[href], input, select, textarea, [tabindex]")].filter(
      (element) => element.getAttribute("tabindex") !== "-1",
    )
    expect(focusable.map((element) => element.textContent.trim())).toEqual(OPTIONS.map(([, text]) => text))
    for (const element of focusable) {
      expect(element.tagName).toBe("BUTTON")
      expect(element.getAttribute("type")).toBe("button")
      expect(element.hasAttribute("tabindex")).toBe(false)
    }
  })

  it("makes the pill decorative: aria-hidden, empty, never focusable, never a button nor a pressed state", () => {
    stubLayout()
    mount()

    const indicator = requireIndicator()
    expect(indicator.getAttribute("aria-hidden")).toBe("true")
    expect(indicator.textContent).toBe("")
    expect(indicator.tagName).not.toBe("BUTTON")
    expect(indicator.hasAttribute("tabindex")).toBe(false)
    expect(indicator.hasAttribute("aria-pressed")).toBe(false)
    expect(indicator.hasAttribute("role")).toBe(false)
    expect(indicator.querySelector("*")).toBeNull()
  })

  it("keeps the group name, its description, the accessible names and aria-pressed of the segments", async () => {
    stubLayout()
    mount()

    expect(group().getAttribute("aria-labelledby")).toBe("segmented-label")
    expect(group().getAttribute("aria-describedby")).toBe("segmented-hint")
    expect(group().textContent.trim()).toBe(OPTIONS.map(([, text]) => text).join(""))
    expect(within(group()).getAllByRole("button").map((button) => button.getAttribute("aria-pressed"))).toEqual([
      "true",
      "false",
      "false",
    ])

    await clickSegment("Moyenne carte")

    expect(within(group()).getAllByRole("button").map((button) => button.getAttribute("aria-pressed"))).toEqual([
      "false",
      "true",
      "false",
    ])
    expect(group().querySelectorAll("[aria-pressed]").length).toBe(OPTIONS.length)
    requireIndicator()
  })
})

describe("criterion 5: Étant donné une page où le script de mesure n'a pas encore tourné ou est absent / Quand le sélecteur s'affiche / Alors l'option active reste identifiable par sa couleur, sans pastille vide ni mal placée", () => {
  it("renders the pill without placing it while the segments cannot be measured (width 0)", () => {
    mount({ initial: "medium" })

    requireIndicator()
    expect(group().hasAttribute("data-segmented-ready")).toBe(false)
    expect(px("--segmented-x")).toBe("")
    expect(px("--segmented-width")).toBe("")
    expect(segment("Moyenne carte").getAttribute("aria-pressed")).toBe("true")
  })

  it("hides the pill until it is placed and lets the active option draw its own background meanwhile", () => {
    const rules = segmentedRules().filter((rule) => !rule.reducedMotion)
    const base = rules.find((rule) => rule.selector === ".ds-segmented__indicator")
    const shown = rules.find((rule) => rule.selector === ".ds-segmented[data-segmented-ready] .ds-segmented__indicator")
    const fallback = rules.find(
      (rule) => rule.selector === '.ds-segmented:not([data-segmented-ready]) .ds-segmented__segment[aria-pressed="true"]',
    )

    expect(valueOf(base.body, "opacity")).toBe("0")
    expect(valueOf(shown.body, "opacity")).toBe("1")
    expect(valueOf(fallback.body, "background")).toMatch(/^var\(--color-/)
  })

  it("works without ResizeObserver (jsdom has none) and still places the pill on mount", () => {
    expect(typeof globalThis.ResizeObserver).toBe("undefined")
    stubLayout()

    expect(() => mount()).not.toThrow()
    expectPillUnder("Petite")
  })
})

describe("criterion 6: Étant donné le fichier du composant / Quand on le contrôle (test de contrat ou grep) / Alors aucune couleur ni durée n'est écrite en dur : seuls les tokens du design system sont utilisés", () => {
  it("writes no colour, duration nor easing curve in Segmented.jsx", () => {
    expect(COMPONENT_SOURCE).not.toMatch(/#[0-9a-fA-F]{3,8}\b/)
    expect(COMPONENT_SOURCE).not.toMatch(/\b(rgba?|hsla?|oklch|cubic-bezier)\(/)
    expect(COMPONENT_SOURCE).not.toMatch(/\b\d+(\.\d+)?m?s\b/)
    expect(COMPONENT_SOURCE).not.toMatch(/\btransition\b\s*[:=]/)
  })

  it("uses only tokens for the colours and durations of the .ds-segmented block of the stylesheet", () => {
    for (const rule of segmentedRules()) {
      expect(rule.body, rule.selector).not.toMatch(/#[0-9a-fA-F]{3,8}\b/)
      expect(rule.body, rule.selector).not.toMatch(/\b(rgba?|hsla?|oklch|cubic-bezier)\(/)
      expect(rule.body, rule.selector).not.toMatch(/\b\d+(\.\d+)?m?s\b/)
    }
  })

  it("adds no style attribute other than the two measured custom properties on the group", async () => {
    stubLayout()
    mount()
    await clickSegment("Moyenne carte")

    const styled = [group(), ...group().querySelectorAll("*")].filter((element) => element.hasAttribute("style"))
    for (const element of styled) {
      expect(element, "only the group may carry the measured properties").toBe(group())
      const names = Array.from({ length: element.style.length }, (_, index) => element.style.item(index)).sort()
      expect(names).toEqual(["--segmented-width", "--segmented-x"])
    }
    expect(styled).toContain(group())
  })
})

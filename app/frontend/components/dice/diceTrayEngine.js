import { cssToken, prefersReducedMotion } from "../../lib/cssToken"
import { STEP } from "./diceConstants"
import { defsOf, readableTurn, relabel } from "./diceGeometry"
import { clack } from "./diceSound"
import { inksOfTheme } from "./diceInk"
import { colorToken, normalizeStyle } from "./diceStyle"
import { simulateInWorker, terminateWorker } from "./simulateInWorker"

// Drives the 3D tray of one canvas: loads three.js on demand, asks the worker
// for the physics, renumbers the dice so that the face up carries the value
// imposed by the server, then replays the recording (or shows the rest at once
// under prefers-reduced-motion).
const smooth = (t) => { const c = Math.max(0, Math.min(1, t)); return c * c * (3 - 2 * c) }
// Duration of the soft settle into the final position, in seconds.
const SETTLE_LEAD = 0.4
const SETTLE_TAIL = 0.2
// Duration of the fade of a die that does not count, in seconds.
const FADE = 0.42

// True when the browser can create a WebGL context.
export function hasWebGL() {
  try {
    const probe = document.createElement("canvas")
    return Boolean(probe.getContext("webgl2") || probe.getContext("webgl"))
  } catch {
    return false
  }
}

// Colours of the current theme, read from the design system tokens.
function readTheme() {
  const dark = getComputedStyle(document.documentElement).colorScheme.includes("dark")
  return {
    dark,
    felt: dark ? cssToken("--g4") : cssToken("--g6"),
    rim: dark ? cssToken("--g2") : cssToken("--g8"),
    ambient: dark ? cssToken("--l-ambient") : cssToken("--g2"),
    ground: dark ? cssToken("--g0") : cssToken("--g6"),
    keyLight: dark ? cssToken("--l-torch-edge") : cssToken("--l-torch-core"),
    softbox: cssToken("--l-torch-core"),
    skyTop: dark ? cssToken("--g5") : cssToken("--g1"),
    skyMid: dark ? cssToken("--g2") : cssToken("--g5"),
    skyBottom: dark ? cssToken("--g0") : cssToken("--g8"),
  }
}

// Light and dark ink of the numbers, from the scene tokens.
function inksOf() {
  return inksOfTheme(isDark())
}

// True when the document is in the dark theme.
const isDark = () => getComputedStyle(document.documentElement).colorScheme.includes("dark")

// Resolved style of each die: its hue as a colour value and its finish.
function stylesOf(roll) {
  return roll.dice.map((die) => {
    const style = normalizeStyle(die)
    return { hex: cssToken(colorToken(style.color)) || cssToken("--g6"), finish: style.finish, inks: inksOf() }
  })
}

// Loads three.js and the scene on demand, and returns the engine of +canvas+.
// +hooks+: onLand(anchors) after a throw rests, onMove() when anchors changed.
export async function createTrayEngine(canvas, hooks) {
  const [THREE, { createDiceScene }] = await Promise.all([import("three"), import("./diceScene")])
  const scene = createDiceScene(THREE, canvas)
  let theme = readTheme()
  scene.applyTheme(theme)
  let raf = 0
  let token = 0
  let current = null
  let landed = false

  // Puts the dice of a record on the table, numbered for the imposed values.
  function place(roll, record) {
    const types = roll.dice.map((d) => d.type)
    const defs = defsOf(types)
    const labels = defs.map((def, i) => relabel(def, record.finals[i].top, roll.dice[i].value))
    const turns = defs.map((def, i) => readableTurn(def, record.finals[i].q, record.finals[i].top))
    scene.setDice(defs, labels, stylesOf(roll), turns)
  }

  // Dims the dice that do not count.
  function dimDropped(roll, k) {
    roll.dice.forEach((die, i) => { if (die.dropped) scene.setDim(i, k) })
  }

  // The dice rest: values above them, announced to the caller.
  function land(roll, animate, tokenAtStart) {
    if (tokenAtStart !== token) return
    landed = true
    scene.render()
    canvas.dataset.read = scene.readFaces().join(",")
    hooks.onLand(scene.anchors(), animate)
  }

  // Replays the recording frame by frame, then fades the losing dice.
  function animate(roll, record, tokenAtStart) {
    const end = record.steps * STEP
    const a = end - SETTLE_LEAD
    const b = end + SETTLE_TAIL
    let start = null
    let nextContact = 0
    const frame = (now) => {
      if (tokenAtStart !== token) return
      if (start === null) start = now
      const t = (now - start) / 1000
      while (nextContact < record.contacts.length && record.contacts[nextContact].t <= t) {
        const c = record.contacts[nextContact++]
        if (hooks.soundOn()) clack(c.v, c.kind)
      }
      scene.pose(record, Math.min(t, end), smooth((t - a) / (b - a)))
      scene.render()
      if (t < b) { raf = requestAnimationFrame(frame); return }
      fadeLosers(roll, tokenAtStart)
    }
    raf = requestAnimationFrame(frame)
  }

  // Fades the dice that do not count, then lands.
  function fadeLosers(roll, tokenAtStart) {
    if (!roll.dice.some((d) => d.dropped)) { land(roll, true, tokenAtStart); return }
    const t0 = performance.now()
    const frame = (now) => {
      if (tokenAtStart !== token) return
      const k = smooth((now - t0) / 1000 / FADE)
      dimDropped(roll, k)
      scene.render()
      if (k < 1) { raf = requestAnimationFrame(frame); return }
      land(roll, true, tokenAtStart)
    }
    raf = requestAnimationFrame(frame)
  }

  // Throws +roll+: simulate off the main thread, then play or show the rest.
  async function throwRoll(roll, { instant = false } = {}) {
    cancelAnimationFrame(raf)
    const mine = ++token
    landed = false
    canvas.dataset.read = ""
    const record = await simulateInWorker(roll.dice.map((d) => d.type), roll.seed)
    if (mine !== token) return
    current = { roll, record }
    place(roll, record)
    scene.fit()
    if (instant || prefersReducedMotion()) {
      scene.pose(record, record.steps * STEP, 1)
      dimDropped(roll, 1)
      land(roll, false, mine)
      return
    }
    scene.pose(record, 0, 0)
    scene.render()
    animate(roll, record, mine)
  }

  // Redraws after a resize or a theme change, keeping the throw on the table.
  function refresh(retheme) {
    if (retheme && landed) {
      theme = readTheme()
      scene.applyTheme(theme)
      if (current) { place(current.roll, current.record); scene.pose(current.record, current.record.steps * STEP, 1); dimDropped(current.roll, 1) }
    }
    scene.fit()
    scene.render()
    if (current && scene.count()) hooks.onMove(scene.anchors())
  }

  // Stops everything and frees the GPU.
  function destroy() {
    token++
    cancelAnimationFrame(raf)
    scene.dispose()
    terminateWorker()
  }

  return { throwRoll, refresh, destroy }
}

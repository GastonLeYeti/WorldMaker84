// Scene of the connected table: the TV of the hero, on the public showcase and on the home page
// of the application. No import: the file is also copied next to the static site by bin/site build.
//
// The TV of the hero tells a short scene, once (about 11 s), drawn like the
// table of the application: never seen = opaque fog, already seen = greyed
// memory of the place (no pawns), visible = the field of view of the
// connected players, stopped by walls.
//   1. The two pawns walk the corridor, the fog lifts in front of them.
//   2. The Loup des brumes comes out of the fog when it enters their view.
//   3. They engage in melee on two cells next to it (one pawn per cell).
//   4. Each character attacks with their own d20, thrown on the table with the
//      application's own 3D engine: Maëlle (magenta, mat) gets 13, Oren
//      (forest green, glass) 12, the second throw a moment after the first.
//      Each result lights up on the tablet when its die rests:
//      "1d20 (13) + 3 = 16", "1d20 (12) + 3 = 15", "Touché · Défense 14".
//   5. Each hit draws a cross-shaped slash and a short flash on the wolf.
//   6. The wolf falls after the second hit; the pawns step into the hall.
// Elsewhere, and under prefers-reduced-motion, the final state is drawn directly.

const COLS = 32, ROWS = 18, CELL = 48, W = COLS * CELL, H = ROWS * CELL, RADIUS = 4
const ROW = 9
// Timeline (seconds). Pawn paths are keyframes [t, x, y]; positions interpolate.
// Scene time: the clock stops at T.rollA until Maëlle's die rests, and at
// T.waitB until Oren's die rests (it is thrown 0.9 s after the first).
const T = { rollA: 5.2, hitA: 5.25, slashA: 5.35, waitB: 6.15, hitB: 6.2, slashB: 6.3, slashLen: 0.65, fallEnd: 7.5, end: 9.4 }
const PATHS = {
  M: [[0, 2.5, 9], [3.4, 14, 9], [3.8, 14, 9], [4.6, 17, 9], [5.0, 18, 8], [7.8, 18, 8], [9.2, 21, 8]],
  O: [[0, 1.2, 9], [3.4, 12.7, 9], [3.8, 12.7, 9], [4.8, 16, 9], [5.2, 17, 9], [7.8, 17, 9], [9.2, 20, 9]],
}
// The two attack rolls, values imposed as by the server; each player's own dice.
const attack = (who, seed, value, color, finish) => ({ id: who, seed, who, mode: "normal", advType: "d20", modifier: 3, total: value + 3,
  dice: [{ type: "d20", value, dropped: false, color, finish }] })
const ROLLS = { a: attack("Maëlle", 7, 13, "accent", "mat"), b: attack("Oren", 3, 12, "forest", "verre") }
const WOLF = { x: 18, y: 9 }

// The map: a small clearing (trees, a pond), a road into a large dungeon:
// corridor, two side rooms, a pillared hall and two far rooms still unknown.
const grid = Array.from({ length: ROWS }, () => Array(COLS).fill("g"))
const paint = (x0, y0, x1, y1, t) => { for (let y = y0; y <= y1; y++) for (let x = x0; x <= x1; x++) grid[y][x] = t }
;[[1, 2], [4, 1], [6, 3], [2, 5], [5, 6], [0, 7], [3, 11], [6, 12], [7, 15], [1, 16], [6, 0], [7, 7]].forEach(([x, y]) => { grid[y][x] = "T" })
paint(0, 13, 4, 17, "s"); paint(1, 14, 3, 17, "w")
paint(0, ROW, 7, ROW, "r")
paint(8, 0, 31, 17, "#")
paint(8, ROW, 17, ROW, "f")
paint(10, 4, 15, 7, "f"); grid[8][12] = "f"
paint(12, 11, 16, 14, "f"); grid[10][14] = "f"
paint(18, 3, 23, 15, "f"); grid[6][20] = "#"; grid[12][20] = "#"
paint(25, 2, 30, 7, "f"); grid[4][24] = "f"
paint(25, 11, 30, 16, "f"); grid[13][24] = "f"
const tokens = [{ x: 12, y: 5, shape: "npc", initial: "V" }]
const wall = (x, y) => x < 0 || y < 0 || x >= COLS || y >= ROWS || grid[y][x] === "#"

// Field of view of one viewer: radius 4, walls stop the line of sight.
const fieldOf = (vx, vy) => {
  const cells = new Set()
  for (let y = 0; y < ROWS; y++) for (let x = 0; x < COLS; x++) {
    if (Math.hypot(x - vx, y - vy) > RADIUS + 0.5) continue
    const n = Math.ceil(Math.hypot(x - vx, y - vy) * 4)
    let clear = true
    for (let k = 1; k < n && clear; k++) {
      const cx = Math.round(vx + ((x - vx) * k) / n), cy = Math.round(vy + ((y - vy) * k) / n)
      if ((cx !== x || cy !== y) && wall(cx, cy)) clear = false
    }
    if (clear) cells.add(y * COLS + x)
  }
  return cells
}
const at = (path, t) => {
  if (t <= path[0][0]) return path[0].slice(1)
  for (let i = 1; i < path.length; i++) {
    const [t1, x1, y1] = path[i]
    if (t <= t1) { const [t0, x0, y0] = path[i - 1]; const k = (t - t0) / (t1 - t0); return [x0 + (x1 - x0) * k, y0 + (y1 - y0) * k] }
  }
  return path[path.length - 1].slice(1)
}
const pawnsAt = (t) => ({ M: at(PATHS.M, t), O: at(PATHS.O, t) })
const visibleAt = (t) => {
  const cells = new Set()
  Object.values(pawnsAt(t)).forEach(([x, y]) => fieldOf(Math.round(x), Math.round(y)).forEach((c) => cells.add(c)))
  return cells
}
const clamp = (v) => Math.max(0, Math.min(1, v))
const resolve = (value) => {
  const probe = document.createElement("span")
  probe.style.color = value
  document.body.append(probe)
  const rgb = getComputedStyle(probe).color.match(/[\d.]+/g).map(Number)
  probe.remove()
  return rgb
}
const css = ([r, g, b, a = 1]) => `color(srgb ${r / 255} ${g / 255} ${b / 255} / ${a})`
const mix = (a, b, t) => a.map((v, i) => Math.round(v + ((b[i] ?? 1) - v) * t))
const grey = ([r, g, b]) => { const l = 0.3 * r + 0.59 * g + 0.11 * b; return [l, l, l] }

let colours
const readColours = () => {
  const m = (n) => resolve(`var(--m-${n})`)
  colours = {
    g: m("grass"), T: m("under"), blade: m("blade"), w: m("water"), ripple: m("ripple"), s: m("shore"), r: m("dirt"),
    f: m("road"), "#": m("ash"), wallTop: m("stone-lo"),
    grid: resolve("var(--l-grid)"), seen: resolve("var(--c-fog-seen)"),
    fog: mix(resolve("var(--l-void)"), resolve("var(--l-ambient)"), 0.16), wisp: resolve("var(--l-ambient)"),
    torch: resolve("var(--l-torch-edge)"), danger: resolve("var(--c-danger)"), plane: resolve("var(--c-plane)"), ink: resolve("var(--c-ink)"),
    dark: matchMedia("(prefers-color-scheme: dark)").matches,
  }
}

// Soft wisps inside the fog, from a fixed seed so they never flicker.
const wisps = (() => {
  const c = document.createElement("canvas"); c.width = W; c.height = H
  let seed = 7
  const rnd = () => ((seed = (seed * 16807) % 2147483647) / 2147483647)
  return { canvas: c, draw: (rgb) => {
    const g = c.getContext("2d"); g.clearRect(0, 0, W, H); seed = 7
    for (let i = 0; i < 60; i++) {
      const x = rnd() * W, y = rnd() * H, r = 40 + rnd() * 140
      const grad = g.createRadialGradient(x, y, 0, x, y, r)
      grad.addColorStop(0, css([...rgb.slice(0, 3), 0.14 + rnd() * 0.16])); grad.addColorStop(1, css([...rgb.slice(0, 3), 0]))
      g.fillStyle = grad; g.fillRect(x - r, y - r, 2 * r, 2 * r)
    }
  } }
})()

const drawCell = (g, x, y, state) => {
  const t = grid[y][x], X = x * CELL, Y = y * CELL
  let base = colours[t]
  if (state === "seen") base = mix(base, grey(base), 0.7)
  g.fillStyle = css(base); g.fillRect(X, Y, CELL, CELL)
  if (t === "#") {
    const top = state === "seen" ? mix(colours.wallTop, grey(colours.wallTop), 0.6) : colours.wallTop
    g.fillStyle = css(top); g.fillRect(X, Y, CELL, CELL * 0.62)
    g.fillStyle = css([255, 255, 255, 0.1]); g.fillRect(X, Y, CELL, 3)
  } else if (t === "T") {
    g.fillStyle = css(state === "seen" ? grey(colours.blade) : colours.blade)
    g.beginPath(); g.arc(X + CELL * 0.45, Y + CELL * 0.42, CELL * 0.3, 0, Math.PI * 2); g.fill()
  } else if (t === "w") {
    g.strokeStyle = css([...(state === "seen" ? grey(colours.ripple) : colours.ripple), 0.55]); g.lineWidth = 2
    g.beginPath(); g.moveTo(X + 10, Y + 22); g.quadraticCurveTo(X + 24, Y + 14, X + 38, Y + 22); g.stroke()
  }
  if (state === "seen") { g.fillStyle = css([...colours.seen.slice(0, 3), Math.min(colours.seen[3] ?? 1, 0.45)]); g.fillRect(X, Y, CELL, CELL) }
}

const drawPawn = (g, px, py, shape, initial) => {
  const X = (px + 0.5) * CELL, Y = (py + 0.5) * CELL, r = CELL * 0.44
  g.save(); g.shadowColor = css([0, 0, 0, 0.45]); g.shadowBlur = 8; g.shadowOffsetY = 3
  g.beginPath()
  if (shape === "player") g.arc(X, Y, r, 0, Math.PI * 2)
  else if (shape === "npc") { g.moveTo(X, Y - r * 1.15); g.lineTo(X + r * 1.15, Y); g.lineTo(X, Y + r * 1.15); g.lineTo(X - r * 1.15, Y); g.closePath() }
  else for (let i = 0; i < 6; i++) { const a = Math.PI / 6 + (i * Math.PI) / 3; g[i ? "lineTo" : "moveTo"](X + r * 1.1 * Math.cos(a), Y + r * 1.1 * Math.sin(a)); if (i === 5) g.closePath() }
  g.fillStyle = css(colours.plane); g.fill(); g.restore()
  g.lineWidth = 3.5; g.strokeStyle = css(colours.ink); g.stroke()
  g.fillStyle = css(colours.ink); g.font = `700 ${Math.round(CELL * 0.42)}px Parkinsans, sans-serif`; g.textAlign = "center"; g.textBaseline = "middle"
  g.fillText(initial, X, Y + 1)
}

// Cross-shaped slash: two strokes drawn one after the other, a short flash.
const drawSlash = (g, p, flash, alpha, turn = 0) => {
  const X = (WOLF.x + 0.5) * CELL, Y = (WOLF.y + 0.5) * CELL, r = CELL * 0.95
  g.save(); g.translate(X, Y); g.rotate(turn); g.translate(-X, -Y)
  if (flash > 0) {
    const glow = g.createRadialGradient(X, Y, 0, X, Y, CELL * 2.4)
    glow.addColorStop(0, css([255, 255, 255, 0.75 * flash])); glow.addColorStop(0.35, css([...colours.danger.slice(0, 3), 0.45 * flash])); glow.addColorStop(1, css([0, 0, 0, 0]))
    g.fillStyle = glow; g.fillRect(X - 3 * CELL, Y - 3 * CELL, 6 * CELL, 6 * CELL)
  }
  g.save(); g.lineCap = "round"; g.lineWidth = CELL * 0.2; g.strokeStyle = css([...colours.danger.slice(0, 3), alpha])
  g.shadowColor = css([...colours.danger.slice(0, 3), 0.8 * alpha]); g.shadowBlur = 10
  const stroke = (x0, y0, x1, y1, k) => { if (k <= 0) return; g.beginPath(); g.moveTo(x0, y0); g.lineTo(x0 + (x1 - x0) * k, y0 + (y1 - y0) * k); g.stroke() }
  stroke(X - r, Y - r, X + r, Y + r, clamp(p * 2))
  stroke(X + r, Y - r, X - r, Y + r, clamp(p * 2 - 1))
  g.restore(); g.restore()
}

// The real dice of the application, loaded after the first paint (three.js and
// cannon-es in their own chunks), one engine per player. throwIt(key)
// resolves when that die rests; any failure (no WebGL, chunk not loaded)
// shows the rest image of that die instead.
export const diceOf = (stage, loadDice) => {
  const canvases = { a: stage.querySelector('[data-dice-canvas="a"]'), b: stage.querySelector('[data-dice-canvas="b"]') }
  if (!canvases.a || !canvases.b) return null
  const rest = (key) => { stage.dataset[key === "a" ? "diceA" : "diceB"] = "rest" }
  const ready = new Promise((resolve) => {
    const load = () => loadDice()
      .then(async (m) => (m.hasWebGL() ? { a: await m.mountDice(canvases.a), b: await m.mountDice(canvases.b) } : null))
      .then(resolve, () => resolve(null))
    ;(window.requestIdleCallback || ((f) => setTimeout(f, 300)))(load, { timeout: 1500 })
  })
  return {
    throwIt: async (key) => {
      const engines = await ready
      if (!engines) { rest(key); await new Promise((r) => setTimeout(r, 600)); return }
      stage.dataset[key === "a" ? "diceA" : "diceB"] = "live"
      await new Promise((resolve) => {
        canvases[key].addEventListener("dice:landed", resolve, { once: true })
        engines[key].throwRoll(ROLLS[key]).catch(() => { rest(key); resolve() })
        setTimeout(resolve, 6000)
      })
    },
  }
}

// Draws the scene on +canvas+: animated once when data-fog is "animate" (and the visitor allows
// motion), the final state otherwise. +loadDice+ imports the dice bundle of the page.
export const mountFog = (canvas, loadDice) => {
  const reduced = matchMedia("(prefers-reduced-motion: reduce)")
  const ctx = canvas.getContext("2d")
  const layer = document.createElement("canvas"); layer.width = W; layer.height = H
  const stage = canvas.closest(".sc-stage")
  const seen = new Set()
  let wolfSince = null
  let now = T.end

  const render = (t) => {
    const w = canvas.clientWidth, h = canvas.clientHeight, dpr = devicePixelRatio || 1
    if (!w || !h) return
    if (canvas.width !== Math.round(w * dpr)) { canvas.width = Math.round(w * dpr); canvas.height = Math.round(h * dpr) }
    const s = Math.max(w / W, h / H)
    ctx.setTransform(s * dpr, 0, 0, s * dpr, ((w - W * s) / 2) * dpr, ((h - H * s) / 2) * dpr)
    const visible = visibleAt(t)
    visible.forEach((c) => seen.add(c))
    for (let y = 0; y < ROWS; y++) for (let x = 0; x < COLS; x++) {
      const id = y * COLS + x
      if (visible.has(id)) drawCell(ctx, x, y, "visible")
      else if (seen.has(id)) drawCell(ctx, x, y, "seen")
    }
    ctx.strokeStyle = css(colours.grid); ctx.lineWidth = 1
    ctx.beginPath()
    for (let x = 0; x <= COLS; x++) { ctx.moveTo(x * CELL, 0); ctx.lineTo(x * CELL, H) }
    for (let y = 0; y <= ROWS; y++) { ctx.moveTo(0, y * CELL); ctx.lineTo(W, y * CELL) }
    ctx.stroke()
    const pawns = pawnsAt(t)
    const [lx, ly] = pawns.M
    const glow = ctx.createRadialGradient((lx + 0.5) * CELL, (ly + 0.5) * CELL, 0, (lx + 0.5) * CELL, (ly + 0.5) * CELL, (RADIUS + 1) * CELL)
    glow.addColorStop(0, css([...colours.torch.slice(0, 3), colours.dark ? 0.34 : 0.2])); glow.addColorStop(1, css([...colours.torch.slice(0, 3), 0]))
    ctx.fillStyle = glow; ctx.fillRect((lx - 6) * CELL, (ly - 6) * CELL, 12 * CELL, 12 * CELL)
    const g = layer.getContext("2d")
    g.clearRect(0, 0, W, H)
    g.fillStyle = css(colours.fog)
    for (let y = 0; y < ROWS; y++) for (let x = 0; x < COLS; x++) if (!seen.has(y * COLS + x)) g.fillRect(x * CELL - 1, y * CELL - 1, CELL + 2, CELL + 2)
    g.globalCompositeOperation = "source-atop"; g.drawImage(wisps.canvas, 0, 0); g.globalCompositeOperation = "source-over"
    ctx.save(); ctx.filter = `blur(${CELL * 0.22}px)`; ctx.drawImage(layer, 0, 0); ctx.restore()
    ctx.drawImage(layer, 0, 0)
    tokens.forEach((tk) => { if (visible.has(tk.y * COLS + tk.x)) drawPawn(ctx, tk.x, tk.y, tk.shape, tk.initial) })
    // The wolf: comes out of the fog, takes the slash, falls.
    const wolfCell = WOLF.y * COLS + WOLF.x
    if (visible.has(wolfCell) && wolfSince === null) wolfSince = t
    if (wolfSince !== null && t < T.fallEnd) {
      const fallStart = T.slashB + T.slashLen, appear = clamp((t - wolfSince) / 0.5), fall = clamp((t - fallStart) / (T.fallEnd - fallStart))
      ctx.save(); ctx.globalAlpha = appear * (1 - fall)
      ctx.translate((WOLF.x + 0.5) * CELL, (WOLF.y + 0.5) * CELL); ctx.scale(1 - 0.35 * fall, 1 - 0.35 * fall); ctx.rotate(fall * 0.9)
      ctx.translate(-(WOLF.x + 0.5) * CELL, -(WOLF.y + 0.5) * CELL)
      drawPawn(ctx, WOLF.x, WOLF.y, "foe", "L"); ctx.restore()
    }
    ;[[T.slashA, 0], [T.slashB, 0.42]].forEach(([start, turn]) => {
      if (t < start) return
      const p = clamp((t - start) / T.slashLen)
      const flash = clamp(1 - Math.abs(t - (start + 0.35)) / 0.35)
      drawSlash(ctx, p, flash, t < T.fallEnd ? 1 : 0.5, turn)
    })
    drawPawn(ctx, pawns.O[0], pawns.O[1], "player", "O")
    drawPawn(ctx, pawns.M[0], pawns.M[1], "player", "M")
  }

  const setPhase = (t) => {
    if (!stage) return
    stage.dataset.phase = t < T.rollA ? "walk" : t < T.hitA ? "roll" : t < T.hitB ? "a" : t < T.end ? "b" : "end"
  }
  const finalState = () => {
    seen.clear(); wolfSince = 0
    for (let t = 0; t <= T.end; t += 0.05) visibleAt(t).forEach((c) => seen.add(c))
    now = T.end; setPhase(now); render(now)
  }
  const refresh = () => { readColours(); wisps.draw(colours.wisp) }

  refresh()
  if (canvas.dataset.fog === "animate" && !reduced.matches) {
    const dice = stage && loadDice && diceOf(stage, loadDice)
    const landed = { a: !dice, b: !dice }
    let last = null, thrown = false
    now = 0
    const step = (ms) => {
      const dt = last === null ? 0 : (ms - last) / 1000
      last = ms
      now = Math.min(T.end, now + dt)
      if (dice && now >= T.rollA && !thrown) {
        thrown = true
        dice.throwIt("a").then(() => { landed.a = true })
        setTimeout(() => dice.throwIt("b").then(() => { landed.b = true }), 900)
      }
      if (now >= T.rollA && !landed.a) now = T.rollA
      else if (now >= T.waitB && !landed.b) now = T.waitB
      setPhase(now); render(now)
      if (now < T.end) requestAnimationFrame(step)
    }
    requestAnimationFrame(step)
  } else {
    finalState()
    if (stage) { stage.dataset.diceA = "rest"; stage.dataset.diceB = "rest" }
  }
  matchMedia("(prefers-color-scheme: dark)").addEventListener("change", () => { refresh(); render(now) })
  new ResizeObserver(() => render(now)).observe(canvas)
  document.fonts && document.fonts.ready.then(() => render(now))
}

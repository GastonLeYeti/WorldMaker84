#!/usr/bin/env node
// Captures the images of the public showcase from the "showcase/*" component previews.
//
//   npm run showcase:capture -- --base http://127.0.0.1:3000 --out site/images [--only hero_results,fog_gm]
//
// Needs a development server (bin/dev) serving the Lookbook previews, Google Chrome (or CHROME_BIN) and
// cwebp (brew install webp). Every element of a preview carrying data-capture="<name>" is photographed in
// both colour schemes, at device pixel ratio 2 (data-capture-within="<selector>" narrows the photograph to
// a descendant), and written as <name>-clair.webp and <name>-sombre.webp:
// metadata stripped, 180 KB at most (250 KB for the two large fog maps). No dependency is added: Chrome is driven through its DevTools
// protocol with the WebSocket and fetch of Node.
import { spawn, spawnSync } from "node:child_process"
import { mkdtempSync, mkdirSync, rmSync, statSync, writeFileSync } from "node:fs"
import { tmpdir } from "node:os"
import path from "node:path"
import { setTimeout as sleep } from "node:timers/promises"

const MAX_BYTES = 180 * 1024
// The two fog maps (40 x 30 cells at device pixel ratio 2) carry more detail than the other images.
const MAX_BYTES_BY_CAPTURE = { "carte-mj": 250 * 1024, "carte-joueur": 250 * 1024 }
const SCHEMES = { clair: "light", sombre: "dark" }
const DEFAULT_CHROME = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"

// Previews to photograph, with the extra time (ms) their content needs to settle (3D, canvas).
export const PREVIEWS = {
  hero_results: 800,
  hero_tablets: 800,
  evening_tablet: 800,
  party_generation: 500,
  party_pitch: 500,
  universe_choice: 500,
  multiverse_duplicates: 500,
  creatures: 500,
  npcs_met: 500,
  sheet_creation: 500,
  sheet_done: 500,
  arsenal: 500,
  bag: 500,
  planning: 1200,
  session_detail: 800,
  tv_screen: 2500,
  map_editor: 2500,
  presence: 800,
  fog_gm: 2500,
  fog_player: 2500,
  dice_tray: 5000,
  combat_turn: 800,
}

// Parses --name value pairs.
function parseArguments(argv) {
  const options = {}
  for (let index = 0; index < argv.length; index += 2) options[argv[index].replace(/^--/, "")] = argv[index + 1]
  return options
}

// Starts Chrome headless on a free debugging port and returns the process and the port.
async function launchChrome(profile) {
  const binary = process.env.CHROME_BIN || DEFAULT_CHROME
  const port = 9300 + Math.floor(Math.random() * 500)
  const child = spawn(binary, [
    "--headless=new", `--remote-debugging-port=${port}`, `--user-data-dir=${profile}`, "--no-first-run",
    "--hide-scrollbars", "--disable-gpu-vsync", "--enable-unsafe-swiftshader", "--use-angle=swiftshader", "about:blank",
  ], { stdio: "ignore" })
  for (let attempt = 0; attempt < 50; attempt += 1) {
    try {
      const response = await fetch(`http://127.0.0.1:${port}/json/version`)
      if (response.ok) return { child, port }
    } catch { /* not ready yet */ }
    await sleep(200)
  }
  throw new Error("Chrome did not start")
}

// A page of Chrome driven through its DevTools protocol.
class Page {
  constructor(socket) {
    this.socket = socket
    this.nextId = 1
    this.pending = new Map()
    socket.addEventListener("message", (event) => {
      const message = JSON.parse(event.data)
      const handler = this.pending.get(message.id)
      if (!handler) return
      this.pending.delete(message.id)
      message.error ? handler.reject(new Error(message.error.message)) : handler.resolve(message.result)
    })
  }

  static async open(port) {
    const target = await (await fetch(`http://127.0.0.1:${port}/json/new?about:blank`, { method: "PUT" })).json()
    const socket = new WebSocket(target.webSocketDebuggerUrl)
    await new Promise((resolve) => socket.addEventListener("open", resolve))
    return new Page(socket)
  }

  send(method, params = {}) {
    const id = this.nextId++
    return new Promise((resolve, reject) => {
      this.pending.set(id, { resolve, reject })
      this.socket.send(JSON.stringify({ id, method, params }))
    })
  }

  async evaluate(expression) {
    const { result, exceptionDetails } = await this.send("Runtime.evaluate", { expression, returnByValue: true, awaitPromise: true })
    if (exceptionDetails) throw new Error(exceptionDetails.text)
    return result.value
  }
}

// Photographs every [data-capture] element of one preview in one colour scheme; returns [name, png buffer].
async function captureScheme(page, url, scheme, settle) {
  await page.send("Emulation.setEmulatedMedia", { features: [
    { name: "prefers-color-scheme", value: scheme }, { name: "prefers-reduced-motion", value: "reduce" },
  ] })
  await page.send("Emulation.setDeviceMetricsOverride", { width: 1400, height: 900, deviceScaleFactor: 2, mobile: false })
  await page.send("Page.navigate", { url })
  await sleep(1500 + settle)
  await page.evaluate("document.fonts.ready.then(() => true)")
  const boxes = await page.evaluate(`[...document.querySelectorAll("[data-capture]")].map((element) => {
    const box = (element.dataset.captureWithin ? element.querySelector(element.dataset.captureWithin) : element).getBoundingClientRect()
    return { name: element.dataset.capture, x: box.x + scrollX, y: box.y + scrollY, width: box.width, height: box.height }
  })`)
  const shots = []
  for (const box of boxes) {
    const { data } = await page.send("Page.captureScreenshot", {
      format: "png", captureBeyondViewport: true, clip: { x: box.x, y: box.y, width: box.width, height: box.height, scale: 1 },
    })
    shots.push([box.name, Buffer.from(data, "base64")])
  }
  return shots
}

// Converts a PNG to WebP without metadata, lowering the quality until the file fits +limit+.
function toWebp(png, target, work, limit) {
  const source = path.join(work, "shot.png")
  writeFileSync(source, png)
  for (let quality = 90; quality >= 40; quality -= 10) {
    const run = spawnSync("cwebp", [ "-quiet", "-q", String(quality), "-m", "6", "-metadata", "none", source, "-o", target ])
    if (run.status !== 0) throw new Error(`cwebp failed: ${run.stderr}`)
    if (statSync(target).size <= limit) return quality
  }
  throw new Error(`${target} stays above ${limit} bytes`)
}

async function main() {
  const options = parseArguments(process.argv.slice(2))
  const base = options.base || "http://127.0.0.1:3000"
  const out = path.resolve(options.out || "site/images")
  const names = options.only ? options.only.split(",") : Object.keys(PREVIEWS)
  const work = mkdtempSync(path.join(tmpdir(), "showcase-"))
  mkdirSync(out, { recursive: true })
  const { child, port } = await launchChrome(path.join(work, "profile"))
  try {
    const page = await Page.open(port)
    for (const name of names) {
      for (const [suffix, scheme] of Object.entries(SCHEMES)) {
        const shots = await captureScheme(page, `${base}/lookbook/preview/showcase/${name}`, scheme, PREVIEWS[name] ?? 1000)
        if (shots.length === 0) throw new Error(`${name}: no [data-capture] element`)
        for (const [capture, png] of shots) {
          const target = path.join(out, `${capture}-${suffix}.webp`)
          const quality = toWebp(png, target, work, MAX_BYTES_BY_CAPTURE[capture] ?? MAX_BYTES)
          console.log(`${name} ${suffix} ${capture}: ${Math.round(statSync(target).size / 1024)} KB (q${quality})`)
        }
      }
    }
  } finally {
    child.kill()
    rmSync(work, { recursive: true, force: true })
  }
}

if (import.meta.url === `file://${process.argv[1]}`) await main()

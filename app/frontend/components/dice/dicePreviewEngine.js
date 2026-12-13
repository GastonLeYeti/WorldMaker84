import { cssToken, prefersReducedMotion } from "../../lib/cssToken"
import { dieDef } from "./diceGeometry"
import { inksOfTheme } from "./diceInk"
import { colorToken, normalizeStyle } from "./diceStyle"

// Sky of the preview, from the scene tokens.
function previewTheme(dark) {
  return {
    skyTop: dark ? cssToken("--g5") : cssToken("--g1"),
    skyMid: dark ? cssToken("--g2") : cssToken("--g5"),
    skyBottom: dark ? cssToken("--g0") : cssToken("--g8"),
    softbox: cssToken("--l-torch-core"),
  }
}

// Mini scene of the style editor: one d20 turning slowly in the player's colour
// and finish. three.js is imported on demand, like the tray.
export async function createPreviewEngine(canvas) {
  const [THREE, scene3d, skinModule] = await Promise.all([import("three"), import("./diceScene"), import("./diceSkin")])
  const renderer = new THREE.WebGLRenderer({ canvas, antialias: true, alpha: true })
  renderer.setPixelRatio(Math.min(2, window.devicePixelRatio || 1))
  renderer.setSize(132, 132, false)
  renderer.toneMapping = THREE.LinearToneMapping
  const scene = new THREE.Scene()
  const camera = new THREE.PerspectiveCamera(28, 1, 0.1, 20)
  camera.position.set(0, 1.2, 4.1)
  camera.lookAt(0, 0, 0)
  const key = new THREE.DirectionalLight(0xfff0dc, 2.6)
  key.position.set(-2, 3, 2.5)
  scene.add(new THREE.HemisphereLight(0xffffff, 0x333333, 1.4), key)
  const pmrem = new THREE.PMREMGenerator(renderer)
  const envs = {}
  const def = dieDef("d20")
  const skin = skinModule.dieSkin(THREE, def, 4)
  const mat = skinModule.dieMaterial(THREE, skin)
  const mesh = new THREE.Mesh(skinModule.dieGeometry(THREE, def, skin.layout), mat)
  scene.add(mesh)
  let raf = 0
  let last = 0
  let angle = 0.6
  let visible = true

  const frame = (now) => {
    raf = 0
    if (last && !prefersReducedMotion()) angle += Math.min(0.05, (now - last) / 1000) * 0.45
    last = now
    mesh.rotation.set(0.35, angle, 0.15)
    renderer.render(scene, camera)
    if (visible && !document.hidden && !prefersReducedMotion()) raf = requestAnimationFrame(frame)
  }
  const wake = () => { if (!raf) { last = 0; raf = requestAnimationFrame(frame) } }
  const observer = typeof IntersectionObserver === "undefined" ? null : new IntersectionObserver(([e]) => { visible = e.isIntersecting; if (visible) wake() })
  observer?.observe(canvas)
  document.addEventListener("visibilitychange", wake)

  return {
    // Dresses the die in a style ({ color, finish }) under the light of the theme.
    show(style) {
      const dark = getComputedStyle(document.documentElement).colorScheme.includes("dark")
      const { color, finish } = normalizeStyle(style)
      scene.environment = envs[dark] || (envs[dark] = scene3d.envTexture(THREE, pmrem, previewTheme(dark)))
      skinModule.dressDie(def, def.labels, { hex: cssToken(colorToken(color)) || cssToken("--g6"), finish, inks: inksOfTheme(getComputedStyle(document.documentElement).colorScheme.includes("dark")) }, skin, mat, { face: def.labels.indexOf(20), rot: 0 })
      wake()
    },
    destroy() {
      cancelAnimationFrame(raf)
      observer?.disconnect()
      document.removeEventListener("visibilitychange", wake)
      skin.textures.forEach((t) => t.dispose())
      mat.dispose()
      mesh.geometry.dispose()
      pmrem.dispose()
      renderer.dispose()
    },
  }
}

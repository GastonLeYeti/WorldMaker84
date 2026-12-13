import { ARENA, STEP } from "./diceConstants"
import { restingFeature } from "./diceGeometry"
import { dieGeometry, dieMaterial, dieSkin, dressDie } from "./diceSkin"

// The 3D table: a felt tray, a key light, and the dice replayed from a
// recording of the physics. Receives the three.js module from the tray, which
// imports it on demand when the popup opens.
const clamp = (v, a, b) => Math.max(a, Math.min(b, v))

// Studio light baked into a PMREM: soft boxes for the highlights on glass and metal.
export function envTexture(THREE, pmrem, dark) {
  const cv = document.createElement("canvas")
  cv.width = 512
  cv.height = 256
  const g = cv.getContext("2d")
  const sky = g.createLinearGradient(0, 0, 0, 256)
  sky.addColorStop(0, dark ? "#4a4038" : "#e8ecf3")
  sky.addColorStop(0.5, dark ? "#191a20" : "#9ca3b2")
  sky.addColorStop(1, dark ? "#050608" : "#4a4f5a")
  g.fillStyle = sky
  g.fillRect(0, 0, 512, 256)
  const box = (x, y, w, h, color) => { g.fillStyle = color; g.filter = "blur(6px)"; g.fillRect(x, y, w, h); g.filter = "none" }
  box(60, 30, 120, 50, dark ? "#ffd7a6" : "#ffffff")
  box(300, 40, 90, 34, dark ? "#c7d3f0" : "#f4f6fb")
  const tex = new THREE.CanvasTexture(cv)
  tex.mapping = THREE.EquirectangularReflectionMapping
  tex.colorSpace = THREE.SRGBColorSpace
  return pmrem.fromEquirectangular(tex).texture
}

// Rounded rectangle path for the rim of the tray.
function roundRect(shape, w, h, r) {
  shape.moveTo(-w / 2 + r, -h / 2)
  shape.lineTo(w / 2 - r, -h / 2)
  shape.quadraticCurveTo(w / 2, -h / 2, w / 2, -h / 2 + r)
  shape.lineTo(w / 2, h / 2 - r)
  shape.quadraticCurveTo(w / 2, h / 2, w / 2 - r, h / 2)
  shape.lineTo(-w / 2 + r, h / 2)
  shape.quadraticCurveTo(-w / 2, h / 2, -w / 2, h / 2 - r)
  shape.lineTo(-w / 2, -h / 2 + r)
  shape.quadraticCurveTo(-w / 2, -h / 2, -w / 2 + r, -h / 2)
  return shape
}

// Felt texture: grain drawn from a fixed seed so the tray never flickers.
function feltCanvas() {
  const S = 256
  const cv = document.createElement("canvas")
  cv.width = S
  cv.height = S
  const g = cv.getContext("2d")
  g.fillStyle = "#808080"
  g.fillRect(0, 0, S, S)
  let seed = 5
  const R = () => { seed = (seed * 16807) % 2147483647; return seed / 2147483647 }
  for (let k = 0; k < 3500; k++) {
    const x = R() * S
    const y = R() * S
    const a = R() * Math.PI
    const l = 2 + R() * 5
    g.strokeStyle = R() < 0.5 ? "rgba(255,255,255,.05)" : "rgba(0,0,0,.09)"
    g.lineWidth = 0.8
    g.beginPath()
    g.moveTo(x, y)
    g.lineTo(x + Math.cos(a) * l, y + Math.sin(a) * l)
    g.stroke()
  }
  return cv
}

// Builds the tray (felt and rim) and returns its group and the materials to tint.
function buildTray(THREE, aniso) {
  const T = 0.7
  const group = new THREE.Group()
  const feltTex = new THREE.CanvasTexture(feltCanvas())
  feltTex.colorSpace = THREE.SRGBColorSpace
  feltTex.wrapS = feltTex.wrapT = THREE.RepeatWrapping
  feltTex.repeat.set(4, 2.6)
  feltTex.anisotropy = aniso
  const feltMat = new THREE.MeshStandardMaterial({ map: feltTex, roughness: 1 })
  const felt = new THREE.Mesh(new THREE.PlaneGeometry(ARENA.w + 0.4, ARENA.d + 0.4), feltMat)
  felt.rotation.x = -Math.PI / 2
  felt.position.y = 0.001
  felt.receiveShadow = true
  const outer = roundRect(new THREE.Shape(), ARENA.w + 2 * T, ARENA.d + 2 * T, 0.9)
  outer.holes.push(roundRect(new THREE.Path(), ARENA.w, ARENA.d, 0.22))
  const rimGeo = new THREE.ExtrudeGeometry(outer, { depth: 0.62, bevelEnabled: true, bevelThickness: 0.1, bevelSize: 0.08, bevelSegments: 4, curveSegments: 10 })
  rimGeo.rotateX(-Math.PI / 2)
  const rimMat = new THREE.MeshPhysicalMaterial({ color: 0x222222, roughness: 0.42, clearcoat: 0.35, clearcoatRoughness: 0.3 })
  const rim = new THREE.Mesh(rimGeo, rimMat)
  rim.castShadow = true
  rim.receiveShadow = true
  group.add(felt, rim)
  return { group, feltMat, rimMat, feltTex }
}

// Soft contact shadow texture under each die.
function blobTexture(THREE) {
  const cv = document.createElement("canvas")
  cv.width = cv.height = 128
  const g = cv.getContext("2d")
  const grd = g.createRadialGradient(64, 64, 0, 64, 64, 64)
  grd.addColorStop(0, "rgba(0,0,0,.62)")
  grd.addColorStop(0.55, "rgba(0,0,0,.22)")
  grd.addColorStop(1, "rgba(0,0,0,0)")
  g.fillStyle = grd
  g.fillRect(0, 0, 128, 128)
  return new THREE.CanvasTexture(cv)
}

// Creates the scene on +canvas+. Returns the handle the tray drives.
export function createDiceScene(THREE, canvas) {
  const scene = new THREE.Scene()
  const renderer = new THREE.WebGLRenderer({ canvas, antialias: true, alpha: true, powerPreference: "high-performance" })
  renderer.setPixelRatio(Math.min(2, window.devicePixelRatio || 1))
  renderer.outputColorSpace = THREE.SRGBColorSpace
  renderer.toneMapping = THREE.LinearToneMapping
  renderer.shadowMap.enabled = true
  renderer.shadowMap.type = THREE.PCFSoftShadowMap
  renderer.setClearColor(0x000000, 0)
  const aniso = renderer.capabilities.getMaxAnisotropy()
  const camera = new THREE.PerspectiveCamera(30, 1, 0.5, 120)
  const pmrem = new THREE.PMREMGenerator(renderer)
  const hemi = new THREE.HemisphereLight(0xffffff, 0x222222, 1)
  const key = new THREE.SpotLight(0xffffff, 1, 0, 0.7, 0.9, 0)
  key.position.set(-4.5, 14, 6.5)
  key.target.position.set(0.3, 0, -0.3)
  key.castShadow = true
  key.shadow.mapSize.set(1024, 1024)
  key.shadow.camera.near = 6
  key.shadow.camera.far = 32
  key.shadow.bias = -0.0004
  key.shadow.normalBias = 0.02
  const tray = buildTray(THREE, aniso)
  scene.add(hemi, key, key.target, tray.group)
  const blobTex = blobTexture(THREE)
  const blobGeo = new THREE.PlaneGeometry(1, 1).rotateX(-Math.PI / 2)
  const geoCache = {}
  const envCache = {}
  const qTmp = new THREE.Quaternion()
  const qFix = new THREE.Quaternion()
  const qPart = new THREE.Quaternion()
  const up = new THREE.Vector3(0, 1, 0)
  const vTmp = new THREE.Vector3()
  let dice = []

  // Colours and light of a theme ({ dark, felt, rim, ambient }).
  function applyTheme(theme) {
    if (!envCache[theme.dark]) envCache[theme.dark] = envTexture(THREE, pmrem, theme.dark)
    scene.environment = envCache[theme.dark]
    if (theme.dark) {
      hemi.color.set(theme.ambient)
      hemi.groundColor.set("#15110c")
      hemi.intensity = 0.32
      key.color.set("#ffc488")
      key.intensity = 11
      key.angle = 0.46
      key.penumbra = 1
    } else {
      hemi.color.set("#e6ebf3")
      hemi.groundColor.set("#7d725f")
      hemi.intensity = 1.25
      key.color.set("#fff0dc")
      key.intensity = 3.1
      key.angle = 0.9
      key.penumbra = 0.8
    }
    tray.feltMat.color.set(theme.felt)
    tray.rimMat.color.set(theme.rim)
  }

  // Frees the dice of the previous throw.
  function clearDice() {
    dice.forEach((d) => {
      scene.remove(d.mesh, d.blob)
      d.mat.dispose()
      d.blob.material.dispose()
      d.skin.textures.forEach((t) => t.dispose())
    })
    dice = []
  }

  // Puts the dice of a throw on the table with their numbering and style.
  function setDice(defs, labelsPerDie, styles, turns) {
    clearDice()
    dice = defs.map((def, i) => {
      const skin = dieSkin(THREE, def, aniso)
      const mat = dieMaterial(THREE, skin)
      const geo = geoCache[def.key] || (geoCache[def.key] = dieGeometry(THREE, def, skin.layout))
      const mesh = new THREE.Mesh(geo, mat)
      mesh.castShadow = true
      mesh.receiveShadow = true
      const blob = new THREE.Mesh(blobGeo, new THREE.MeshBasicMaterial({ map: blobTex, transparent: true, depthWrite: false }))
      blob.scale.setScalar(def.radius * 2.7)
      blob.renderOrder = 1
      dressDie(def, labelsPerDie[i], styles[i], skin, mat, turns[i])
      scene.add(mesh, blob)
      return { def, mesh, mat, blob, skin, labels: labelsPerDie[i], dim: 0 }
    })
  }

  // Pose of every die at time t of a recording, with the soft settle blended in at the end.
  function pose(rec, t, settle) {
    const n = rec.frames.length
    const f = clamp(t / STEP, 0, n - 1)
    const i0 = Math.min(n - 2, Math.floor(f))
    const a = f - i0
    const A = rec.frames[i0]
    const B = rec.frames[i0 + 1]
    dice.forEach((d, i) => {
      const o = i * 7
      const m = d.mesh
      m.position.set(A[o] + (B[o] - A[o]) * a, A[o + 1] + (B[o + 1] - A[o + 1]) * a, A[o + 2] + (B[o + 2] - A[o + 2]) * a)
      THREE.Quaternion.slerpFlat(qTmp, 0, A, o + 3, B, o + 3, a)
      m.quaternion.set(qTmp[0], qTmp[1], qTmp[2], qTmp[3])
      if (settle > 0) {
        qFix.setFromUnitVectors(vTmp.set(...rec.finals[i].align).normalize(), up)
        qPart.identity().slerp(qFix, settle)
        m.quaternion.premultiply(qPart)
        m.position.y += (d.def.restH - m.position.y) * settle
      }
      d.blob.position.set(m.position.x, 0.004, m.position.z)
      d.blob.material.opacity = (1 - clamp(Math.max(0, m.position.y - d.def.restH) / 2.6, 0, 1)) * (1 - d.dim * 0.6)
    })
  }

  // Fades a die that does not count (loser of an advantage or disadvantage).
  function setDim(i, k) {
    const d = dice[i]
    d.dim = k
    d.mat.opacity = 1 - 0.5 * k
    d.mat.color.setRGB(1 - 0.35 * k, 1 - 0.42 * k, 1 - 0.3 * k)
    d.blob.material.opacity = 1 - k * 0.6
  }

  // Top-of-die anchor of each die on screen, in CSS pixels.
  function anchors() {
    const w = canvas.clientWidth
    const h = canvas.clientHeight
    return dice.map((d) => {
      d.mesh.updateMatrixWorld()
      let top = Infinity
      d.def.V.forEach((v) => { vTmp.set(...v).applyMatrix4(d.mesh.matrixWorld).project(camera); top = Math.min(top, ((1 - vTmp.y) / 2) * h) })
      vTmp.copy(d.mesh.position).project(camera)
      return { x: ((vTmp.x + 1) / 2) * w, y: top - 4 }
    })
  }

  // Value actually facing up on each die, read back from its final orientation.
  function readFaces() {
    return dice.map((d) => {
      const q = [d.mesh.quaternion.x, d.mesh.quaternion.y, d.mesh.quaternion.z, d.mesh.quaternion.w]
      return d.labels[restingFeature(d.def, q).top]
    })
  }

  // Fits the arena in the canvas: the camera backs off until the tray fits.
  function fit() {
    const w = canvas.clientWidth
    const h = canvas.clientHeight
    if (!w || !h) return
    renderer.setSize(w, h, false)
    camera.aspect = w / h
    const el = (54 * Math.PI) / 180
    const dir = new THREE.Vector3(0, Math.sin(el), Math.cos(el))
    const target = new THREE.Vector3(0, 0, 0.35)
    const margin = Math.min(24, w * 0.03)
    const pts = []
    const s = new THREE.Vector3()
    ;[-1, 1].forEach((sx) => [-1, 1].forEach((sz) => [0, 1.4].forEach((y) => pts.push(new THREE.Vector3((sx * ARENA.w) / 2, y, (sz * ARENA.d) / 2)))))
    let lo = 6
    let hi = 90
    for (let k = 0; k < 30; k++) {
      const mid = (lo + hi) / 2
      camera.position.copy(target).addScaledVector(dir, mid)
      camera.lookAt(target)
      camera.updateMatrixWorld()
      camera.updateProjectionMatrix()
      const ok = pts.every((p) => {
        s.copy(p).project(camera)
        const px = ((s.x + 1) / 2) * w
        return px >= margin && px <= w - margin && Math.abs(s.y) <= 0.9
      })
      if (ok) hi = mid; else lo = mid
    }
    camera.position.copy(target).addScaledVector(dir, hi)
    camera.lookAt(target)
    camera.updateMatrixWorld()
    camera.updateProjectionMatrix()
  }

  // Frees every GPU resource.
  function dispose() {
    clearDice()
    Object.values(geoCache).forEach((g) => g.dispose())
    tray.feltTex.dispose()
    pmrem.dispose()
    renderer.dispose()
  }

  return { applyTheme, setDice, pose, setDim, anchors, readFaces, fit, dispose, render: () => renderer.render(scene, camera), count: () => dice.length }
}

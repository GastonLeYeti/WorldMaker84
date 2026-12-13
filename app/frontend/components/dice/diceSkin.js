import { add, cross, dot, mul, sub, unit } from "./vec"
import { FINISH_PARAMS, bodyPaint, inkFor } from "./diceStyle"

// Skin of a die: one canvas atlas per die (a cell per face plus a plain cell for
// the bevels) with the numbers engraved in the interface typeface, and the
// physical material of its finish. Needs three.js, which the tray loads on demand.
const ATLAS_MARGIN = 0.04
// Number size relative to the inscribed circle of the face, per die type.
const GLYPH = { d4: 0.8, d6: 1.2, d8: 1.4, d10: 1.3, d12: 1.25, d20: 1.55 }

// Neutral grey of the bump and transmission maps (data, not a design colour), in percent of white.
const grey = (percent, alpha = 1) => `hsl(0 0% ${percent}% / ${alpha})`

// An offscreen canvas of at least 1 x 1.
function layer(w, h) {
  const canvas = document.createElement("canvas")
  canvas.width = Math.max(1, Math.ceil(w))
  canvas.height = Math.max(1, Math.ceil(h))
  return canvas
}

// Cell layout of the atlas.
export function atlasLayout(def) {
  const n = def.faces.length + 1
  const cols = Math.ceil(Math.sqrt(n))
  return { cols, rows: Math.ceil(n / cols), cell: def.faces.length <= 8 ? 256 : 192 }
}

// Position of a 3D point of a face in its atlas cell (u right, v up, in [0, 1]).
export function cellUV(f, p) {
  const r = sub(p, f.c)
  const k = (0.5 * (1 - 2 * ATLAS_MARGIN)) / f.ext
  return [0.5 + dot(r, f.right) * k, 0.5 + dot(r, f.up) * k]
}

// One engraved number: ink in the colour map, a soft recess in the bump map, an
// opaque spot in the transmission map so it stays painted on glass, and an
// underline for 6 and 9 on the large dice.
function glyphTo(ctxs, text, x, y, rot, size, colors, underline) {
  const [g, b, t] = ctxs
  const draw = (ctx, fill, blur) => {
    ctx.save()
    ctx.translate(x, y)
    ctx.rotate(rot)
    ctx.font = `700 ${size.toFixed(1)}px Parkinsans, "Avenir Next", system-ui, sans-serif`
    ctx.textAlign = "center"
    ctx.textBaseline = "alphabetic"
    const m = ctx.measureText(text)
    const asc = m.actualBoundingBoxAscent || size * 0.7
    const base = (asc - (m.actualBoundingBoxDescent || 0)) / 2
    if (blur) ctx.filter = `blur(${blur}px)`
    ctx.fillStyle = fill
    ctx.fillText(text, 0, base)
    if (underline) ctx.fillRect(-(m.width * 0.62) / 2, base + size * 0.12, m.width * 0.62, Math.max(2, size * 0.075))
    ctx.restore()
  }
  g.save()
  g.shadowColor = grey(0, 0.35)
  g.shadowBlur = size * 0.04
  g.shadowOffsetY = size * 0.02
  draw(g, colors.ink, 0)
  g.restore()
  draw(b, grey(29), Math.max(0.6, size * 0.012))
  draw(t, grey(0), 0)
}

// Paints the numbers of a die for a numbering and a colour pair.
export function paintSkin(def, labels, colors, skin, turn) {
  const { cols, rows, cell } = skin.layout
  const W = cols * cell
  const H = rows * cell
  const ctxs = [skin.map, skin.bump, skin.trans].map((c) => c.getContext("2d"))
  ;[colors.body, grey(82), grey(100)].forEach((fill, i) => { ctxs[i].fillStyle = fill; ctxs[i].fillRect(0, 0, W, H) })
  const px = (i, p) => {
    const [u, v] = cellUV(def.faces[i], p)
    return [((i % cols) + u) * cell, (Math.floor(i / cols) + 1 - v) * cell]
  }
  const inrPx = (f) => (f.inr / f.ext) * 0.5 * (1 - 2 * ATLAS_MARGIN) * cell
  def.faces.forEach((f, i) => {
    if (def.byVertex) {
      const [cx, cy] = px(i, f.c)
      f.idx.forEach((q) => {
        const [vx, vy] = px(i, def.V[q])
        glyphTo(ctxs, String(labels[q]), cx + (vx - cx) * 0.56, cy + (vy - cy) * 0.56, Math.atan2(vx - cx, -(vy - cy)), inrPx(f) * GLYPH.d4, colors, false)
      })
      return
    }
    const shift = def.type === "d10" ? -0.16 : f.idx.length === 3 ? -0.04 : 0
    const [x, y] = px(i, add(f.c, mul(f.up, f.ext * shift)))
    const text = String(labels[i])
    const mark = (text === "6" || text === "9") && def.sides > 8
    const rot = turn && turn.face === i ? turn.rot : 0
    glyphTo(ctxs, text, x, y, rot, inrPx(f) * GLYPH[def.type] * (text.length > 1 ? 0.8 : 1), colors, mark)
  })
  skin.textures.forEach((tex) => { tex.needsUpdate = true })
}

// Atlas canvases and textures of one die.
export function dieSkin(THREE, def, anisotropy) {
  const layout = atlasLayout(def)
  const map = layer(layout.cols * layout.cell, layout.rows * layout.cell)
  const bump = layer(map.width, map.height)
  const trans = layer(map.width, map.height)
  const textures = [map, bump, trans].map((canvas) => {
    const tex = new THREE.CanvasTexture(canvas)
    tex.anisotropy = anisotropy
    return tex
  })
  textures[0].colorSpace = THREE.SRGBColorSpace
  return { layout, map, bump, trans, textures, mapTex: textures[0], bumpTex: textures[1], transTex: textures[2] }
}

// Physical material of a die; always in the transparent pass so that fading a
// die needs no shader recompile.
export function dieMaterial(THREE, skin) {
  return new THREE.MeshPhysicalMaterial({ map: skin.mapTex, bumpMap: skin.bumpTex, bumpScale: 2.2, metalness: 0, transparent: true })
}

// Applies a finish: glass is a transmissive material tinted by its depth, pearl
// is iridescent.
export function applyFinish(mat, skin, style) {
  const f = FINISH_PARAMS[style.finish] || FINISH_PARAMS.mat
  const glass = style.finish === "verre"
  if ((mat.transmission > 0) !== glass) mat.needsUpdate = true
  mat.transmission = glass ? 1 : 0
  mat.transmissionMap = glass ? skin.transTex : null
  mat.thickness = glass ? 0.9 : 0
  mat.ior = 1.5
  mat.attenuationColor.set(style.hex)
  mat.attenuationDistance = glass ? 3.6 : Infinity
  mat.iridescence = f.iridescence || 0
  mat.iridescenceIOR = 1.6
  mat.roughness = f.roughness
  mat.metalness = f.metalness
  mat.clearcoat = f.clearcoat
  mat.clearcoatRoughness = f.clearcoatRoughness
  mat.envMapIntensity = f.env
}

// Paints and dresses one die for a style ({ hex, finish }).
export function dressDie(def, labels, style, skin, mat, turn) {
  const paint = bodyPaint(style.hex, style.finish)
  paintSkin(def, labels, { body: paint, ink: inkFor(paint, style.inks) }, skin, turn)
  applyFinish(mat, skin, style)
}

// Bevelled geometry of a die: inset faces, bevel strips and corner caps.
export function dieGeometry(THREE, def, layout) {
  const W = def.radius * (def.type === "d4" ? 0.05 : 0.065)
  const pos = []
  const nor = []
  const uv = []
  const { cols, rows } = layout
  const atlas = (i, u, v) => [((i % cols) + u) / cols, 1 - (Math.floor(i / cols) + 1 - v) / rows]
  const plainUV = atlas(def.faces.length, 0.5, 0.5)
  const tri = (P, N, U) => {
    const gn = cross(sub(P[1], P[0]), sub(P[2], P[0]))
    const order = dot(gn, add(add(N[0], N[1]), N[2])) < 0 ? [0, 2, 1] : [0, 1, 2]
    order.forEach((k) => { pos.push(...P[k]); nor.push(...N[k]); uv.push(...U[k]) })
  }
  const inset = insetFaces(def, W)
  def.faces.forEach((f, i) => {
    const P = f.idx.map((q) => inset[i].get(q))
    const U = P.map((p) => atlas(i, ...cellUV(f, p)))
    for (let k = 1; k < P.length - 1; k++) tri([P[0], P[k], P[k + 1]], [f.n, f.n, f.n], [U[0], U[k], U[k + 1]])
    f.idx.forEach((q1, k) => bevelStrip(def, inset, i, q1, f.idx[(k + 1) % f.idx.length], tri, plainUV))
  })
  def.V.forEach((v, q) => cornerCap(def, inset, v, q, tri, plainUV))
  const geo = new THREE.BufferGeometry()
  geo.setAttribute("position", new THREE.Float32BufferAttribute(pos, 3))
  geo.setAttribute("normal", new THREE.Float32BufferAttribute(nor, 3))
  geo.setAttribute("uv", new THREE.Float32BufferAttribute(uv, 2))
  geo.computeBoundingSphere()
  return geo
}

// Inset outline of every face, by vertex index.
function insetFaces(def, W) {
  return def.faces.map((f) => {
    const p = f.idx.map((q) => def.V[q])
    const L = p.length
    const m = new Map()
    p.forEach((v, i) => {
      const a = cross(f.n, unit(sub(v, p[(i - 1 + L) % L])))
      const b = cross(f.n, unit(sub(p[(i + 1) % L], v)))
      m.set(f.idx[i], add(v, mul(add(a, b), W / (1 + dot(a, b)))))
    })
    return m
  })
}

// Bevel strip along the edge q1-q2 of face i (drawn once, from the lower face).
function bevelStrip(def, inset, i, q1, q2, tri, plainUV) {
  const f = def.faces[i]
  const j = def.faces.findIndex((g, gi) => gi !== i && g.idx.includes(q1) && g.idx.includes(q2))
  if (j < i) return
  const g = def.faces[j]
  const A = inset[i].get(q1)
  const B = inset[i].get(q2)
  const C = inset[j].get(q2)
  const D = inset[j].get(q1)
  tri([A, B, C], [f.n, f.n, g.n], [plainUV, plainUV, plainUV])
  tri([A, C, D], [f.n, g.n, g.n], [plainUV, plainUV, plainUV])
}

// Cap closing the corner q between the insets of the faces around it.
function cornerCap(def, inset, v, q, tri, plainUV) {
  const axis = unit(v)
  const around = def.faces.map((f, i) => ({ f, i })).filter(({ f }) => f.idx.includes(q))
  const first = sub(inset[around[0].i].get(q), v)
  const e1 = unit(sub(first, mul(axis, dot(first, axis))))
  const e2 = cross(axis, e1)
  const angle = ({ i }) => { const r = sub(inset[i].get(q), v); return Math.atan2(dot(r, e2), dot(r, e1)) }
  around.sort((a, b) => angle(a) - angle(b))
  for (let k = 1; k < around.length - 1; k++) {
    const s = [around[0], around[k], around[k + 1]]
    tri(s.map(({ i }) => inset[i].get(q)), s.map(({ f }) => f.n), [plainUV, plainUV, plainUV])
  }
}

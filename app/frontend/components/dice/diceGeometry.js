import { SIDES } from "./diceRules"
import { add, argmax, argmin, cross, dist, dot, len, mean, mul, rotate, sub, unit } from "./vec"

// Geometry of the six dice: vertices, faces, numbering, symmetries. Pure maths,
// used by the physics (in the worker) and by the renderer alike.
export { SIDES }
// Circumradius of each die, in table units (a grid cell is 1).
const RADIUS = { d4: 0.98, d6: 0.86, d8: 0.9, d10: 0.86, d12: 0.9, d20: 0.94 }
const PHI = (1 + Math.sqrt(5)) / 2
// cos(k * 36 deg) written with square roots only, so every engine computes the same bits.
const COS36 = [1, PHI / 2, (PHI - 1) / 2, -(PHI - 1) / 2, -PHI / 2, -1, -PHI / 2, -(PHI - 1) / 2, (PHI - 1) / 2, PHI / 2]
const SIN36 = COS36.map((c, k) => (k % 5 === 0 ? 0 : (k < 5 ? 1 : -1) * Math.sqrt(1 - c * c)))
const SIGNS = [1, -1]

// Vertices of the d10 (pentagonal trapezohedron) before scaling.
function d10Vertices() {
  const c = COS36[1]
  const d = 0.1056
  const h = (d * (1 + c)) / (1 - c)
  const out = [[0, h, 0], [0, -h, 0]]
  for (let k = 0; k < 10; k++) out.push([COS36[k], k % 2 ? -d : d, SIN36[k]])
  return out
}

// Vertices of the d12 (dodecahedron) before scaling.
function d12Vertices() {
  const a = 1 / PHI
  const out = []
  SIGNS.forEach((x) => SIGNS.forEach((y) => SIGNS.forEach((z) => out.push([x, y, z]))))
  SIGNS.forEach((y) => SIGNS.forEach((z) => {
    out.push([0, y * a, z * PHI], [y * a, z * PHI, 0], [y * PHI, 0, z * a])
  }))
  return out
}

// Vertices of the d20 (icosahedron) before scaling.
function d20Vertices() {
  const out = []
  SIGNS.forEach((y) => SIGNS.forEach((z) => out.push([0, y, z * PHI], [y, z * PHI, 0], [y * PHI, 0, z])))
  return out
}

// Vertices of a die type before scaling.
function rawVertices(type) {
  switch (type) {
    case "d4": return [[1, 1, 1], [1, -1, -1], [-1, 1, -1], [-1, -1, 1]]
    case "d6": return SIGNS.flatMap((x) => SIGNS.flatMap((y) => SIGNS.map((z) => [x, y, z])))
    case "d8": return [[1, 0, 0], [-1, 0, 0], [0, 1, 0], [0, -1, 0], [0, 0, 1], [0, 0, -1]]
    case "d10": return d10Vertices()
    case "d12": return d12Vertices()
    default: return d20Vertices()
  }
}

// Faces of a convex polyhedron centred on the origin, vertices counter-clockwise seen from outside.
function computeFaces(V) {
  const faces = []
  const seen = new Set()
  const EPS = 1e-7
  for (let i = 0; i < V.length; i++) for (let j = i + 1; j < V.length; j++) for (let k = j + 1; k < V.length; k++) {
    let n = cross(sub(V[j], V[i]), sub(V[k], V[i]))
    if (len(n) < 1e-9) continue
    n = unit(n)
    let d = dot(n, V[i])
    if (d < 0) { n = mul(n, -1); d = -d }
    if (V.some((v) => dot(n, v) - d > EPS)) continue
    const key = n.map((x) => Math.round(x * 1e5)).join(",")
    if (seen.has(key)) continue
    seen.add(key)
    const idx = V.map((_, q) => q).filter((q) => Math.abs(dot(n, V[q]) - d) < EPS)
    const c = mean(idx.map((q) => V[q]))
    const e1 = unit(sub(V[idx[0]], c))
    const e2 = cross(n, e1)
    const angle = (q) => { const r = sub(V[q], c); return Math.atan2(dot(r, e2), dot(r, e1)) }
    idx.sort((a, b) => angle(a) - angle(b))
    faces.push({ idx, n, d, c })
  }
  return faces
}

// Reading direction of the number on a face: the top of the glyphs points that way.
function faceUp(type, V, f) {
  const p = f.idx.map((q) => V[q])
  if (type === "d6") return unit(sub(mean([p[0], p[1]]), f.c))
  if (type === "d10") return unit(sub(V[f.idx.find((q) => q < 2)], f.c))
  return unit(sub(p[0], f.c))
}

// Standard numbering: opposite faces add up to sides + 1; a d4 is numbered by its vertices.
function defaultLabels(def) {
  if (def.byVertex) return [1, 2, 3, 4]
  const sides = def.sides
  const labels = Array(sides).fill(0)
  let k = 1
  def.features.forEach((f, i) => {
    if (labels[i]) return
    const j = def.features.findIndex((g) => dot(f, g) < -0.9999)
    labels[i] = k
    labels[j] = sides + 1 - k
    k++
  })
  return labels
}

// Every rotation mapping the die onto itself, as a permutation of its features
// (faces, or vertices for a d4).
function symmetryPerms(V, F) {
  const near = (a, b) => dist(a, b) < 1e-6
  const others = F.map((f, i) => i).filter((i) => i > 0 && Math.abs(dot(F[0], F[i])) < 1 - 1e-9)
  const r = others.reduce((b, i) => (dot(F[0], F[i]) > dot(F[0], F[b]) ? i : b), others[0])
  const cosRef = dot(F[0], F[r])
  const frame = (a, b) => { const e2 = unit(sub(b, mul(a, dot(a, b)))); return [a, e2, cross(a, e2)] }
  const A = frame(F[0], F[r])
  const perms = []
  const keys = new Set()
  F.forEach((ft, t) => F.forEach((fs, s) => {
    if (s === t || Math.abs(dot(ft, fs) - cosRef) > 1e-6) return
    const B = frame(ft, fs)
    const R = (x) => add(add(mul(B[0], dot(A[0], x)), mul(B[1], dot(A[1], x))), mul(B[2], dot(A[2], x)))
    if (!V.every((v) => V.some((w) => near(R(v), w)))) return
    const perm = F.map((f) => F.findIndex((g) => near(R(f), g)))
    const key = perm.join(",")
    if (perm.includes(-1) || keys.has(key)) return
    keys.add(key)
    perms.push(perm)
  }))
  return perms
}

// Frame of one face: reading direction, extent and inscribed radius.
function dressFace(type, V, f) {
  const p = f.idx.map((q) => V[q])
  f.up = faceUp(type, V, f)
  f.right = cross(f.up, f.n)
  f.ext = Math.max(...p.map((v) => dist(v, f.c)))
  f.inr = Math.min(...p.map((v, i) => {
    const w = p[(i + 1) % p.length]
    const e = unit(sub(w, v))
    const r = sub(f.c, v)
    return len(sub(r, mul(e, dot(r, e))))
  }))
}

// Everything the physics and the renderer need to know about one die type.
function buildDef(type, size) {
  const raw = rawVertices(type)
  const scale = (RADIUS[type] * size) / Math.max(...raw.map(len))
  const V = raw.map((v) => mul(v, scale))
  const faces = computeFaces(V)
  faces.forEach((f) => dressFace(type, V, f))
  const byVertex = type === "d4"
  const def = { type, key: `${type}@${size}`, V, faces, byVertex, sides: SIDES[type], radius: RADIUS[type] * size, restH: faces[0].d }
  def.features = byVertex ? V.map(unit) : faces.map((f) => f.n)
  def.labels = defaultLabels(def)
  def.perms = symmetryPerms(V, def.features)
  return def
}

const DEFS = {}
// Cached definition of a die type at a size factor.
export function dieDef(type, size = 1) {
  const key = `${type}@${size}`
  return DEFS[key] || (DEFS[key] = buildDef(type, size))
}

// Dice shrink slightly when many share the table, so ten still roll freely.
export const sizeFor = (count) => (count <= 6 ? 1 : count <= 8 ? 0.9 : 0.84)

// Definitions of every die of a throw, in order.
export const defsOf = (types) => types.map((type) => dieDef(type, sizeFor(types.length)))

// Numbering of a die renumbered by one of its own symmetries so that feature
// +top+ carries +value+: the physics decides which face lands up, the server
// decides the value, and this reconciles them without changing the trajectory.
export function relabel(def, top, value) {
  const from = def.labels.indexOf(value)
  const perm = def.perms.find((p) => p[from] === top)
  const out = Array(def.labels.length)
  def.labels.forEach((v, i) => { out[perm[i]] = v })
  return out
}

// Which feature points up for an orientation, and the world direction that must end up vertical.
export function restingFeature(def, q) {
  const top = argmax(def.features.map((f) => rotate(q, f)[1]))
  if (!def.byVertex) return { top, align: rotate(q, def.features[top]) }
  const lowest = argmin(def.faces.map((f) => rotate(q, f.n)[1]))
  return { top, align: mul(rotate(q, def.faces[lowest].n), -1) }
}

// Turn of the number on the top face so that it reads upright from the players'
// side of the table (the camera looks towards -z). Null for a d4.
export function readableTurn(def, q, top) {
  if (def.byVertex) return null
  const f = def.faces[top]
  const inverse = [-q[0], -q[1], -q[2], q[3]]
  const away = rotate(inverse, [0, 0, -1])
  return { face: top, rot: Math.atan2(dot(away, f.right), dot(away, f.up)) }
}

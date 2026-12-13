import * as C from "cannon-es"
import { ARENA, STEP } from "./diceConstants"
import { defsOf, restingFeature } from "./diceGeometry"
import { add, mixSeed, mul, mulberry32, sub, unit } from "./vec"

// Seeded, recorded physics of a throw: cannon-es runs the dice on a tray out of
// sight, every step is recorded, and the renderer replays the recording. The
// outcome of the physics never decides a value: the server does (see relabel).
const GRAVITY = 40
const MAX_STEPS = 840
const REST_STEPS = 22
const MAX_ATTEMPTS = 40
// Fixed per-step damping, applied by hand: Math.pow is not guaranteed bit-identical across engines.
const LIN_KEEP = 0.999
const ANG_KEEP = 0.9982
// A resting die must lie within 4 degrees of its face.
const FLAT_COS = 0.99756

// Unit vector drawn uniformly by rejection (square roots only).
function randUnit(R) {
  for (;;) {
    const v = [R() * 2 - 1, R() * 2 - 1, R() * 2 - 1]
    const l2 = v[0] * v[0] + v[1] * v[1] + v[2] * v[2]
    if (l2 > 1e-4 && l2 <= 1) return mul(v, 1 / Math.sqrt(l2))
  }
}

// Uniform random orientation by rejection in the 4-ball.
function randQuat(R) {
  for (;;) {
    const q = [R() * 2 - 1, R() * 2 - 1, R() * 2 - 1, R() * 2 - 1]
    const l2 = q[0] * q[0] + q[1] * q[1] + q[2] * q[2] + q[3] * q[3]
    if (l2 > 1e-4 && l2 <= 1) return q.map((x) => x / Math.sqrt(l2))
  }
}

// Where the dice enter: one edge of the tray, in rows, towards a common area.
function entryLayout(defs, R) {
  const { w, d } = ARENA
  const pick = R()
  const edge = pick < 0.5 ? "near" : pick < 0.75 ? "left" : "right"
  const target = [(R() - 0.5) * w * 0.36, 0, (R() - 0.5) * d * 0.3 - 0.4]
  const along = (R() - 0.5) * 0.5
  const gap = Math.max(...defs.map((def) => def.radius)) * 2.5
  const inX = w / 2 - 1
  const inZ = d / 2 - 1
  const span = edge === "near" ? 2 * inX : 2 * inZ
  return { edge, target, along, gap, inX, inZ, span, perRow: Math.max(1, Math.floor(span / gap) + 1) }
}

// Initial position, velocity and spin of every die.
function launchState(defs, R, force) {
  const n = defs.length
  const L = entryLayout(defs, R)
  return defs.map((_, k) => {
    const row = Math.floor(k / L.perRow)
    const inRow = Math.min(L.perRow, n - row * L.perRow)
    const col = k % L.perRow
    const slack = Math.max(0, L.span - (inRow - 1) * L.gap)
    const off = L.along * slack + (col - (inRow - 1) / 2) * L.gap
    const back = row * L.gap * 0.95
    const y = 2.4 + R() * 1.3 + (k % 2) * 0.5 + row * 0.7
    const p = L.edge === "near" ? [off, y, L.inZ - back] : [(L.edge === "left" ? -1 : 1) * (L.inX - back), y, off]
    const lane = (off - L.along * slack) * (n > 3 ? 0.6 : 0.2)
    const aimAt = L.edge === "near" ? [L.target[0] + lane, 0, L.target[2]] : [L.target[0], 0, L.target[2] + lane]
    const aim = sub([aimAt[0] + (R() - 0.5) * 1.2, 0, aimAt[2] + (R() - 0.5) * 1.2], p)
    const dir = unit([aim[0], 0, aim[2]])
    const speed = force * (8.5 + R() * 4)
    return {
      p,
      q: randQuat(R),
      v: [dir[0] * speed, 0.6 + R() * 2.2, dir[2] * speed],
      w: mul(randUnit(R), Math.sqrt(force) * (11 + R() * 13)),
    }
  })
}

// The tray: a floor and four walls, plus a ceiling.
function buildWorld() {
  const world = new C.World({ gravity: new C.Vec3(0, -GRAVITY, 0) })
  world.allowSleep = false
  world.broadphase = new C.NaiveBroadphase()
  world.solver.iterations = 18
  const mDie = new C.Material("die")
  const mFloor = new C.Material("floor")
  const mWall = new C.Material("wall")
  world.addContactMaterial(new C.ContactMaterial(mDie, mFloor, { friction: 0.34, restitution: 0.3 }))
  world.addContactMaterial(new C.ContactMaterial(mDie, mWall, { friction: 0.05, restitution: 0.5 }))
  world.addContactMaterial(new C.ContactMaterial(mDie, mDie, { friction: 0.16, restitution: 0.45 }))
  const plane = (material, position, normal, kind) => {
    const body = new C.Body({ mass: 0, material, shape: new C.Plane() })
    body.position.set(...position)
    body.quaternion.setFromVectors(new C.Vec3(0, 0, 1), new C.Vec3(...normal))
    body.kind = kind
    world.addBody(body)
  }
  const { w, d, ceil } = ARENA
  plane(mFloor, [0, 0, 0], [0, 1, 0], "floor")
  plane(mWall, [-w / 2, 0, 0], [1, 0, 0], "wall")
  plane(mWall, [w / 2, 0, 0], [-1, 0, 0], "wall")
  plane(mWall, [0, 0, -d / 2], [0, 0, 1], "wall")
  plane(mWall, [0, 0, d / 2], [0, 0, -1], "wall")
  plane(mWall, [0, ceil, 0], [0, -1, 0], "wall")
  return { world, mDie }
}

// One rigid body per die, with a contact recorder for the sound.
function buildBodies(world, mDie, defs, states, contacts, clock) {
  return states.map((s, i) => {
    const def = defs[i]
    const shape = new C.ConvexPolyhedron({ vertices: def.V.map((v) => new C.Vec3(...v)), faces: def.faces.map((f) => f.idx) })
    const body = new C.Body({ mass: 1, material: mDie, shape, linearDamping: 0, angularDamping: 0 })
    body.position.set(...s.p)
    body.quaternion.set(...s.q)
    body.velocity.set(...s.v)
    body.angularVelocity.set(...s.w)
    body.kind = "die"
    body.index = i
    body.addEventListener("collide", (e) => {
      if (e.body.kind === "die" && e.body.index < i) return
      const v = Math.abs(e.contact.getImpactVelocityAlongNormal())
      if (v > 0.6) contacts.push({ t: clock.step * STEP, v, kind: e.body.kind, die: i })
    })
    world.addBody(body)
    return body
  })
}

// Position and orientation of every body: 7 floats per die.
function snapshot(bodies) {
  const f = new Float32Array(bodies.length * 7)
  bodies.forEach((b, i) => {
    const o = i * 7
    f.set([b.position.x, b.position.y, b.position.z, b.quaternion.x, b.quaternion.y, b.quaternion.z, b.quaternion.w], o)
  })
  return f
}

const quatOf = (b) => [b.quaternion.x, b.quaternion.y, b.quaternion.z, b.quaternion.w]

// True when a body lies flat on the table, not cocked on an edge or on another die.
function lying(def, b) {
  return restingFeature(def, quatOf(b)).align[1] >= FLAT_COS && Math.abs(b.position.y - def.restH) < 0.06
}

// A die at rest cocked against another one or a wall slips off it, as on a real table.
function nudge(b, bodies, R) {
  const others = bodies.filter((o) => o !== b)
  const nearest = others.length
    ? others.reduce((m, o) => (o.position.distanceTo(b.position) < m.position.distanceTo(b.position) ? o : m))
    : null
  const away = nearest && nearest.position.distanceTo(b.position) < 2.2
    ? unit([b.position.x - nearest.position.x + (R() - 0.5) * 0.3, 0, b.position.z - nearest.position.z + (R() - 0.5) * 0.3])
    : unit([(R() - 0.5) || 0.1, 0, (R() - 0.5) || 0.1])
  const home = unit([-b.position.x + (R() - 0.5), 0, -b.position.z + (R() - 0.5)])
  const dir = unit(add(away, mul(home, 0.9)))
  b.velocity.set(dir[0] * 3, 2.8 + R() * 1.0, dir[2] * 3)
  b.angularVelocity.set(...mul(randUnit(R), 6 + R() * 4))
}

// Final pose and resting feature of every die.
function finalsOf(bodies, defs) {
  return bodies.map((b, i) => {
    const q = quatOf(b)
    const p = [b.position.x, b.position.y, b.position.z]
    const r = restingFeature(defs[i], q)
    return { p, q, top: r.top, align: r.align, flat: lying(defs[i], b) }
  })
}

// Runs one seeded throw in a fresh world and records every step.
function runOnce(defs, seed, force) {
  const R = mulberry32(seed)
  const { world, mDie } = buildWorld()
  const contacts = []
  const clock = { step: 0 }
  const bodies = buildBodies(world, mDie, defs, launchState(defs, R, force), contacts, clock)
  const frames = [snapshot(bodies)]
  const slow = bodies.map(() => 0)
  const nudges = bodies.map(() => 0)
  let still = 0
  for (clock.step = 1; clock.step <= MAX_STEPS; clock.step++) {
    bodies.forEach((b) => { b.velocity.scale(LIN_KEEP, b.velocity); b.angularVelocity.scale(ANG_KEEP, b.angularVelocity) })
    world.step(STEP)
    frames.push(snapshot(bodies))
    const calm = bodies.every((b) => b.velocity.lengthSquared() < 0.004 && b.angularVelocity.lengthSquared() < 0.012)
    still = calm ? still + 1 : 0
    bodies.forEach((b, i) => {
      slow[i] = b.velocity.lengthSquared() < 0.05 && b.angularVelocity.lengthSquared() < 0.2 ? slow[i] + 1 : 0
      if (slow[i] < 12 || nudges[i] >= 8 || lying(defs[i], b)) return
      nudge(b, bodies, R)
      nudges[i]++
      slow[i] = 0
      still = 0
    })
    if (still >= REST_STEPS && clock.step > 60) break
  }
  const finals = finalsOf(bodies, defs)
  return { frames, contacts, finals, ok: still >= REST_STEPS && finals.every((f) => f.flat), steps: frames.length - 1 }
}

// Simulates a throw of +types+ (list of die types): reseeds until every die
// lies flat on the table, never cocked on an edge or on another die.
export function simulateThrow(types, seed, force = 1) {
  const defs = defsOf(types)
  let rec
  for (let k = 0; k < MAX_ATTEMPTS; k++) {
    rec = runOnce(defs, mixSeed(seed, k), force)
    rec.attempts = k + 1
    if (rec.ok) break
  }
  return rec
}

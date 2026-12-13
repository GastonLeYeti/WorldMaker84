// Minimal 3D vector and quaternion helpers shared by the dice geometry and the
// physics: plain arrays, no dependency, identical results on every engine.
export const add = (a, b) => [a[0] + b[0], a[1] + b[1], a[2] + b[2]]
export const sub = (a, b) => [a[0] - b[0], a[1] - b[1], a[2] - b[2]]
export const mul = (a, s) => [a[0] * s, a[1] * s, a[2] * s]
export const dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2]
export const cross = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]]
export const len = (a) => Math.sqrt(dot(a, a))
export const unit = (a) => mul(a, 1 / len(a))
export const dist = (a, b) => len(sub(a, b))
export const mean = (points) => mul(points.reduce(add, [0, 0, 0]), 1 / points.length)
export const argmax = (list) => list.reduce((best, value, index) => (value > list[best] ? index : best), 0)
export const argmin = (list) => list.reduce((best, value, index) => (value < list[best] ? index : best), 0)

// Rotates the vector +v+ by the unit quaternion +q+ ([x, y, z, w]).
export function rotate(q, v) {
  const u = [q[0], q[1], q[2]]
  const t = mul(cross(u, v), 2)
  return add(add(v, mul(t, q[3])), cross(u, t))
}

// Seeded PRNG (mulberry32): the same seed gives the same sequence on every engine.
export function mulberry32(seed) {
  let a = seed >>> 0
  return () => {
    a = (a + 0x6d2b79f5) >>> 0
    let t = Math.imul(a ^ (a >>> 15), 1 | a)
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296
  }
}

// Seed of the k-th attempt of a throw, derived from the public seed.
export function mixSeed(seed, k) {
  let h = (seed ^ Math.imul(k + 1, 0x9e3779b1)) >>> 0
  h = Math.imul(h ^ (h >>> 16), 0x85ebca6b) >>> 0
  h = Math.imul(h ^ (h >>> 13), 0xc2b2ae35) >>> 0
  return (h ^ (h >>> 16)) >>> 0
}

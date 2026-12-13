import { describe, expect, it } from "vitest"
import { SIDES, defsOf, dieDef, readableTurn, relabel, restingFeature } from "./diceGeometry"
import { simulateThrow } from "./diceSimulation"
import { mulberry32 } from "./vec"

const TYPES = Object.keys(SIDES)

describe("die definitions", () => {
  it.each(TYPES)("%s has as many features as sides, numbered 1..N", (type) => {
    const def = dieDef(type)
    expect(def.features).toHaveLength(SIDES[type])
    expect([...def.labels].sort((a, b) => a - b)).toEqual(Array.from({ length: SIDES[type] }, (_, i) => i + 1))
  })

  it.each(TYPES)("%s has symmetries that can bring any face to the top", (type) => {
    const def = dieDef(type)
    def.features.forEach((_, top) => {
      def.labels.forEach((value) => {
        expect(relabel(def, top, value)[top]).toBe(value)
      })
    })
  })
})

describe("relabel", () => {
  it.each(TYPES)("keeps %s a valid numbering whatever face lands up, over many seeds", (type) => {
    const def = dieDef(type)
    const sides = SIDES[type]
    for (let seed = 1; seed <= 400; seed++) {
      const R = mulberry32(seed)
      const top = Math.floor(R() * sides)
      const value = 1 + Math.floor(R() * sides)
      const labels = relabel(def, top, value)
      expect(labels[top]).toBe(value)
      expect([...labels].sort((a, b) => a - b)).toEqual(Array.from({ length: sides }, (_, i) => i + 1))
    }
  })

  it("keeps opposite faces adding up to sides + 1 on a d6", () => {
    const def = dieDef("d6")
    const labels = relabel(def, 2, 5)
    def.features.forEach((f, i) => {
      const j = def.features.findIndex((g) => f[0] * g[0] + f[1] * g[1] + f[2] * g[2] < -0.9999)
      expect(labels[i] + labels[j]).toBe(7)
    })
  })
})

describe("simulated throws", () => {
  const MIX = ["d20", "d12", "d10", "d8", "d6", "d4", "d20", "d6", "d6", "d10"]

  it("shows on the top face the value imposed by the server, over many seeds", () => {
    const defs = defsOf(MIX)
    for (let seed = 1; seed <= 25; seed++) {
      const R = mulberry32(seed * 7919)
      const values = MIX.map((type) => 1 + Math.floor(R() * SIDES[type]))
      const record = simulateThrow(MIX, seed)
      record.finals.forEach((final, i) => {
        const labels = relabel(defs[i], final.top, values[i])
        const read = restingFeature(defs[i], final.q)
        expect(labels[read.top]).toBe(values[i])
        expect(read.align[1]).toBeGreaterThan(0.99)
      })
    }
  }, 120000)

  it("replays identically from the same seed", () => {
    const a = simulateThrow(["d20", "d6"], 4242)
    const b = simulateThrow(["d20", "d6"], 4242)
    expect(a.steps).toBe(b.steps)
    expect(Array.from(a.frames.at(-1))).toEqual(Array.from(b.frames.at(-1)))
  })

  it("gives every die but the d4 a readable turn", () => {
    const def = dieDef("d20")
    expect(readableTurn(def, [0, 0, 0, 1], 0).face).toBe(0)
    expect(readableTurn(dieDef("d4"), [0, 0, 0, 1], 0)).toBeNull()
  })
})

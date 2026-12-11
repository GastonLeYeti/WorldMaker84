import { describe, expect, it } from "vitest"
import { pawnOutline } from "./pawnShapes"

describe("pawnOutline", () => {
  it("draws a player as a disc", () => {
    expect(pawnOutline("player", 10)).toEqual({ type: "circle" })
  })

  it("falls back to the disc for an unknown or missing kind", () => {
    expect(pawnOutline(undefined, 10)).toEqual({ type: "circle" })
    expect(pawnOutline("dragon", 10)).toEqual({ type: "circle" })
  })

  it("draws an NPC as a diamond scaled to the radius", () => {
    expect(pawnOutline("npc", 10)).toEqual({ type: "polygon", points: [0, -10, 10, 0, 0, 10, -10, 0] })
  })

  it("draws a hostile as a hexagon", () => {
    expect(pawnOutline("hostile", 10).points).toHaveLength(12)
  })
})

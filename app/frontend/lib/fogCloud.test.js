import { describe, expect, it } from "vitest"
import { drawFogCloud, noise } from "./fogCloud"

const palette = { cloud: "cloud-base", cloudLit: "cloud-lit", cloudShade: "cloud-shade" }

// A recording stand-in for a 2D context: counts the calls that matter.
function recorder() {
  const calls = { fillRect: [], arc: 0, clip: 0 }
  return {
    calls,
    ctx: {
      fillStyle: "", globalAlpha: 1,
      save() {}, restore() {}, beginPath() {}, rect() {}, fill() {},
      clip() { calls.clip += 1 },
      arc() { calls.arc += 1 },
      fillRect(...args) { calls.fillRect.push(args) },
    },
  }
}

describe("drawFogCloud", () => {
  it("draws nothing for a map without unseen cells", () => {
    const { ctx, calls } = recorder()
    drawFogCloud(ctx, [["visible", "seen"], ["seen", "visible"]], 10, palette)
    expect(calls.fillRect).toHaveLength(0)
    expect(calls.arc).toBe(0)
  })

  it("fades only on the edges of an unseen cell facing a non-unseen cell, outside the cloud", () => {
    const { ctx, calls } = recorder()
    drawFogCloud(ctx, [["unseen", "visible"]], 10, palette)
    // one edge (east), six bands, all to the right of the unseen cell (x >= 10) and within 0.4 cell
    expect(calls.fillRect).toHaveLength(6)
    calls.fillRect.forEach(([x, , w]) => {
      expect(x).toBeGreaterThanOrEqual(10)
      expect(x + w).toBeLessThanOrEqual(10 + 4 + 1e-9)
    })
  })

  it("has no fade between two unseen cells and none at the border of the map", () => {
    const { ctx, calls } = recorder()
    drawFogCloud(ctx, [["unseen", "unseen"]], 10, palette)
    expect(calls.fillRect).toHaveLength(0)
  })

  it("is deterministic", () => {
    expect(noise(3, 4, 1)).toBe(noise(3, 4, 1))
    expect(noise(3, 4, 1)).toBeGreaterThanOrEqual(0)
    expect(noise(3, 4, 1)).toBeLessThan(1)
  })
})

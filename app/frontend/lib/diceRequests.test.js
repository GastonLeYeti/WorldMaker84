import { describe, expect, it } from "vitest"
import { toEntry, toResult } from "./diceRequests"

const event = (over = {}) => ({
  id: 5, mode: "virtual", author: "Maëlle", advantage: "none", advantage_sides: null, modifier: 0,
  dice: [{ sides: 20, value: 12, kept: true }], total: 12, critical: null, ...over,
})

describe("diceRequests style of the author", () => {
  it("paints the dice with author_dice_style when the server sends it", () => {
    const style = { color: "violet", finish: "verre" }
    expect(toResult(event({ author_dice_style: style })).dice[0]).toMatchObject(style)
    expect(toEntry(event({ author_dice_style: style })).result.dice[0]).toMatchObject(style)
  })

  it("falls back to the default style without it or with an unknown one", () => {
    expect(toResult(event()).dice[0]).toMatchObject({ color: "accent", finish: "mat" })
    expect(toResult(event({ author_dice_style: { color: "x", finish: "y" } })).dice[0]).toMatchObject({ color: "accent", finish: "mat" })
  })
})

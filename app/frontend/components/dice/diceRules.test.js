import { describe, expect, it } from "vitest"
import {
  MAX_DICE, canAddDie, canUseAdvantage, compositionSize, formulaText, parsePhysicalValues,
  physicalSize, presentTypes, resolveAdvType, resolveMode, signed, throwLayout,
} from "./diceRules"

describe("composition ceiling", () => {
  it("counts the dice of a composition", () => {
    expect(compositionSize({ d20: 1, d6: 2 })).toBe(3)
  })

  it("accepts dice up to 10 and refuses the 11th", () => {
    expect(canAddDie({ d6: 9 }, "d6", "normal", "d20")).toBe(true)
    expect(canAddDie({ d6: 10 }, "d6", "normal", "d20")).toBe(false)
  })

  it("counts the second roll of an advantage in the ceiling", () => {
    expect(physicalSize({ d20: 1, d6: 8 }, "advantage", "d20")).toBe(10)
    expect(canAddDie({ d20: 1, d6: 8 }, "d6", "advantage", "d20")).toBe(false)
    expect(canAddDie({ d20: 1, d6: 8 }, "d6", "normal", "d20")).toBe(true)
  })

  it("refuses advantage when the ten dice are already there", () => {
    expect(canUseAdvantage({ d6: 10 })).toBe(false)
    expect(canUseAdvantage({ d6: 9 })).toBe(true)
    expect(canUseAdvantage({})).toBe(false)
  })

  it("falls back to normal when a mode no longer fits", () => {
    expect(resolveMode({ d6: 10 }, "advantage")).toBe("normal")
    expect(resolveMode({ d6: 2 }, "disadvantage")).toBe("disadvantage")
  })
})

describe("advantage by die type", () => {
  it("applies to the chosen type when present, else to the biggest die", () => {
    expect(resolveAdvType({ d20: 1, d6: 2 }, "d6")).toBe("d6")
    expect(resolveAdvType({ d6: 2 }, "d20")).toBe("d6")
    expect(resolveAdvType({}, "d20")).toBeNull()
  })

  it("rolls exactly one die of the chosen type twice and leaves the others", () => {
    const { types, pair } = throwLayout({ d20: 1, d6: 3 }, "advantage", "d6")
    expect(types).toEqual(["d20", "d6", "d6", "d6", "d6"])
    expect(pair).toEqual([1, 2])
    expect(types.filter((t) => t === "d6")).toHaveLength(4)
    expect(types.length).toBeLessThanOrEqual(MAX_DICE)
  })

  it("has no pair in normal mode", () => {
    expect(throwLayout({ d20: 2 }, "normal", "d20")).toEqual({ types: ["d20", "d20"], pair: null })
  })

  it("lists the biggest die first", () => {
    expect(presentTypes({ d4: 1, d20: 1, d8: 2 })).toEqual(["d20", "d8", "d4"])
  })
})

describe("formula", () => {
  it("writes the composition with a signed modifier", () => {
    expect(formulaText({ d20: 1, d6: 2 }, 2)).toBe("1d20 + 2d6 + 2")
    expect(formulaText({ d20: 1 }, -1)).toBe("1d20 − 1")
    expect(formulaText({ d20: 1 }, 0)).toBe("1d20")
    expect(formulaText({}, 0)).toBe("")
    expect(signed(0)).toBe("+0")
  })
})

describe("physical roll entry", () => {
  const types = ["d20", "d6", "d6"]

  it("reads one value per die", () => {
    expect(parsePhysicalValues("15, 4 2", types)).toEqual({ values: [15, 4, 2] })
  })

  it("refuses a value outside the die", () => {
    expect(parsePhysicalValues("15, 7, 2", types).error).toEqual({ code: "range", position: 2, type: "d6", max: 6 })
    expect(parsePhysicalValues("0, 4, 2", types).error.code).toBe("range")
    expect(parsePhysicalValues("a, 4, 2", types).error.code).toBe("range")
  })

  it("refuses a wrong number of values", () => {
    expect(parsePhysicalValues("15, 4", types).error).toEqual({ code: "count", expected: 3 })
  })

  it("refuses more than 10 dice", () => {
    const eleven = Array(11).fill("d6")
    expect(parsePhysicalValues("1 1 1 1 1 1 1 1 1 1 1", eleven).error).toEqual({ code: "too_many", max: 10 })
    expect(parsePhysicalValues("1 1 1 1 1 1 1 1 1 1 1", types).error.code).toBe("too_many")
  })

  it("accepts exactly 10 dice", () => {
    expect(parsePhysicalValues("1 2 3 4 5 6 1 2 3 4", Array(10).fill("d6")).values).toHaveLength(10)
  })
})

import { readFileSync } from "node:fs"
import { join } from "node:path"
import { describe, expect, it } from "vitest"
import { INK_TOKENS } from "./diceInk"
import { DICE_COLORS, DICE_FINISHES, bodyPaint, colorToken, contrast, inkFor, normalizeStyle } from "./diceStyle"



const css = readFileSync(join(process.cwd(), "app/assets/stylesheets/tokens.css"), "utf8")

// [light, dark] values of a token written with light-dark() or var().
function pairOf(name) {
  const line = css.split("\n").find((l) => l.trim().startsWith(`${name}:`))
  const ld = /light-dark\((#[0-9A-Fa-f]{6}), (#[0-9A-Fa-f]{6})\)/.exec(line)
  if (ld) return [ld[1], ld[2]]
  const ref = /var\((--[\w-]+)\)/.exec(line)
  return pairOf(ref[1])
}

describe("dice hues", () => {
  it("defines the eight hues in the two themes", () => {
    expect(DICE_COLORS).toHaveLength(8)
    DICE_COLORS.forEach((color) => expect(pairOf(colorToken(color))).toHaveLength(2))
  })

  it.each(DICE_COLORS.flatMap((color) => [[color, 0], [color, 1]]))(
    "%s keeps its number at 4.5:1 on every finish (theme %i)",
    (color, theme) => {
      const hue = pairOf(colorToken(color))[theme]
      DICE_FINISHES.forEach((finish) => {
        const paint = bodyPaint(hue, finish)
        const tokens = INK_TOKENS[theme ? "dark" : "light"]
        const inks = { light: pairOf(tokens.light)[theme], dark: pairOf(tokens.dark)[theme] }
        expect(contrast(inkFor(paint, inks), paint)).toBeGreaterThanOrEqual(4.5)
      })
    },
  )

  it("falls back to the accent hue in mat finish", () => {
    expect(normalizeStyle({ color: "pink", finish: "glossy" })).toEqual({ color: "accent", finish: "mat" })
  })
})

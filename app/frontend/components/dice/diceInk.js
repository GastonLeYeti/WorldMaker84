import { cssToken } from "../../lib/cssToken"

// Light and dark ink of the engraved numbers, from the design system tokens of
// the current theme (the test checks 4.5:1 on every hue and finish).
export const INK_TOKENS = {
  light: { dark: "--g10", light: "--l-torch-core" },
  dark: { dark: "--l-void", light: "--g10" },
}

// Inks of the theme: { light, dark } as resolved colours.
export function inksOfTheme(dark) {
  const tokens = INK_TOKENS[dark ? "dark" : "light"]
  return { light: cssToken(tokens.light), dark: cssToken(tokens.dark) }
}

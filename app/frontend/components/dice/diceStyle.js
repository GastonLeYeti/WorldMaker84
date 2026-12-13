// Look of a die: one of eight named hues (tokens --dice-*) and one of four
// finishes. Both come from the player's settings; the tray only paints them.
export const DICE_COLORS = ["accent", "graphite", "ivory", "forest", "midnight", "blood", "amber", "violet"]
export const DICE_FINISHES = ["mat", "verre", "metal", "nacre"]
export const DEFAULT_STYLE = { color: "accent", finish: "mat" }

// Name of the token that carries a hue.
export const colorToken = (color) => `--dice-${color}`

// A style safe to paint: unknown names fall back to the defaults.
export function normalizeStyle(style = {}) {
  return {
    color: DICE_COLORS.includes(style.color) ? style.color : DEFAULT_STYLE.color,
    finish: DICE_FINISHES.includes(style.finish) ? style.finish : DEFAULT_STYLE.finish,
  }
}

// [r, g, b] of a colour written as a six digit hexadecimal or as computed by the browser (three numbers).
export function toRgb(color) {
  const hex = /^#([0-9a-f]{6})/i.exec(color)
  if (hex) {
    const n = parseInt(hex[1], 16)
    return [n >> 16, (n >> 8) & 255, n & 255]
  }
  const rgb = /(\d+)[ ,]+(\d+)[ ,]+(\d+)/.exec(color)
  return rgb ? [Number(rgb[1]), Number(rgb[2]), Number(rgb[3])] : [128, 128, 128]
}

// Hexadecimal text of an [r, g, b] triple.
export const toHex = (rgb) => `#${rgb.map((v) => v.toString(16).padStart(2, "0")).join("")}`

// Lightens (amount > 0) a colour towards white; returns hexadecimal text.
export function lighten(color, amount) {
  return toHex(toRgb(color).map((v) => Math.round(v + (255 - v) * amount)))
}

// WCAG relative luminance of a colour.
export function luminance(color) {
  const [r, g, b] = toRgb(color).map((value) => {
    const c = value / 255
    return c <= 0.03928 ? c / 12.92 : ((c + 0.055) / 1.055) ** 2.4
  })
  return 0.2126 * r + 0.7152 * g + 0.0722 * b
}

// WCAG contrast ratio between two colours.
export function contrast(a, b) {
  const [hi, lo] = [luminance(a), luminance(b)].sort((x, y) => y - x)
  return (hi + 0.05) / (lo + 0.05)
}

// Colour painted on the faces. Glass keeps the hue itself: its depth tints the
// light that passes, so a lightened paint would put a dark ink on a dark die.
export const bodyPaint = (color, finish) => (finish === "nacre" ? lighten(color, 0.16) : color)

// Ink of the numbers with the best contrast on a body colour, among the light
// and the dark ink of the theme ({ light, dark }, read from the tokens).
export const inkFor = (paint, inks) => (contrast(inks.light, paint) >= contrast(inks.dark, paint) ? inks.light : inks.dark)

// Physical material parameters of each finish (three.js MeshPhysicalMaterial).
export const FINISH_PARAMS = {
  mat: { roughness: 0.62, metalness: 0, clearcoat: 0.08, clearcoatRoughness: 0.5, env: 0.8 },
  verre: { roughness: 0.05, metalness: 0, clearcoat: 1, clearcoatRoughness: 0.04, env: 1.25 },
  metal: { roughness: 0.3, metalness: 0.85, clearcoat: 0.35, clearcoatRoughness: 0.22, env: 1.4 },
  nacre: { roughness: 0.22, metalness: 0.1, clearcoat: 1, clearcoatRoughness: 0.08, env: 1.2, iridescence: 1 },
}

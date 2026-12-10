// Canvas drawing cannot use CSS variables directly: read the design system
// tokens of tokens.css from the document (empty string when not loaded).
// A token written with light-dark() or color-mix() is resolved to a plain
// colour through a probe element, so that the canvas gets the active theme.
export function cssToken(name) {
  const raw = getComputedStyle(document.documentElement).getPropertyValue(name).trim()
  if (!/^(light-dark|color-mix|var)\(/.test(raw)) return raw
  const probe = document.createElement("span")
  probe.style.color = `var(${name})`
  document.documentElement.appendChild(probe)
  const resolved = getComputedStyle(probe).color
  probe.remove()
  return resolved || raw
}

// True when the user asks for less motion (prefers-reduced-motion: reduce).
export function prefersReducedMotion() {
  return typeof window.matchMedia === "function" && window.matchMedia("(prefers-reduced-motion: reduce)").matches
}

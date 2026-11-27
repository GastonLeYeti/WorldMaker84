// Canvas drawing cannot use CSS variables directly: read the design system
// tokens of tokens.css from the document (empty string when not loaded).
export function cssToken(name) {
  return getComputedStyle(document.documentElement).getPropertyValue(name).trim()
}

// True when the user asks for less motion (prefers-reduced-motion: reduce).
export function prefersReducedMotion() {
  return typeof window.matchMedia === "function" && window.matchMedia("(prefers-reduced-motion: reduce)").matches
}

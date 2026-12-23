import { useLayoutEffect, useRef } from "react"
import { cssToken, prefersReducedMotion } from "./cssToken"

const ENTRANCE = [{ opacity: 0, transform: "translateY(-8px)" }, { opacity: 1, transform: "none" }]

// Layout position of every [data-slide] element of +root+, by key. offsetTop
// ignores the transforms, so an animation still running does not disturb it.
function positionsIn(root) {
  const elements = [...root.querySelectorAll("[data-slide]")]
  return new Map(elements.map((element) => [element.dataset.slide, { element, top: element.offsetTop }]))
}

// Slides the [data-slide] elements of a container from their previous place to
// the new one after each render, and fades the new ones in: a person visibly
// moves from one list to the other. The container must be the offset parent
// (position: relative). Nothing moves under prefers-reduced-motion.
export function useSlide() {
  const root = useRef(null)
  const previous = useRef(null)

  useLayoutEffect(() => {
    if (!root.current) return
    const before = previous.current
    const after = positionsIn(root.current)
    previous.current = new Map([...after].map(([key, { top }]) => [key, top]))
    if (!before || prefersReducedMotion() || !root.current.animate) return

    const timing = { duration: parseFloat(cssToken("--d2")) || 0, easing: cssToken("--ease") || "ease" }
    after.forEach(({ element, top }, key) => {
      if (!before.has(key)) return element.animate(ENTRANCE, timing)
      const offset = before.get(key) - top
      if (offset !== 0) element.animate([{ transform: `translateY(${offset}px)` }, { transform: "none" }], timing)
    })
  })

  return root
}

import { useCallback, useEffect, useLayoutEffect, useRef } from "react"

// Design system segmented control (ds-segmented): a group of real buttons, the
// chosen one announced by aria-pressed. +options+ are [value, text] pairs.
// A single decorative pill slides under the active button; its geometry is
// written through the CSSOM (the CSP forbids style attributes), mirroring
// app/javascript/controllers/segmented_controller.js so components.css serves both.
export default function Segmented({ labelledBy, describedBy, options, value, onChange, disabledValues = [], invalid = false, className = "" }) {
  const groupRef = useRef(null)
  const userChoice = useRef(false)

  // Places the pill under the aria-pressed button, when it can be measured.
  const place = useCallback(() => {
    const group = groupRef.current
    const active = group?.querySelector("[aria-pressed='true']")
    if (!active || active.offsetWidth === 0) return
    group.style.setProperty("--segmented-x", `${active.offsetLeft}px`)
    group.style.setProperty("--segmented-width", `${active.offsetWidth}px`)
    group.setAttribute("data-segmented-ready", "")
  }, [])

  // The pill follows the selection; the slide is armed only after a user's choice.
  useLayoutEffect(() => {
    const group = groupRef.current
    if (!userChoice.current) group.removeAttribute("data-segmented-animate")
    place()
    if (userChoice.current && group.hasAttribute("data-segmented-ready")) {
      group.setAttribute("data-segmented-animate", "")
    }
  }, [value, options, place])

  // Resizes re-place the pill without animation.
  useEffect(() => {
    const group = groupRef.current
    if (!group || typeof ResizeObserver === "undefined") return undefined
    const observer = new ResizeObserver(() => {
      group.removeAttribute("data-segmented-animate")
      place()
    })
    observer.observe(group)
    return () => observer.disconnect()
  }, [place])

  const choose = (optionValue) => {
    userChoice.current = true
    onChange(optionValue)
  }

  return (
    <div ref={groupRef} role="group" aria-labelledby={labelledBy} aria-describedby={describedBy || undefined} aria-invalid={invalid ? "true" : undefined} className={`ds-segmented ${className}`.trim()}>
      <span className="ds-segmented__indicator" aria-hidden="true" />
      {options.map(([optionValue, text]) => (
        <button
          key={optionValue}
          type="button"
          className="ds-segmented__segment"
          aria-pressed={optionValue === value ? "true" : "false"}
          disabled={disabledValues.includes(optionValue)}
          onClick={() => choose(optionValue)}
        >
          {text}
        </button>
      ))}
    </div>
  )
}

import { useEffect, useRef, useState } from "react"
import MapCanvas from "./MapCanvas"

// Size assumed before the container is measured (and without ResizeObserver).
const FALLBACK = { width: 800, height: 380 }
const MARGIN = 8
const MIN_CELL = 8
const MAX_CELL = 96
// Pawn names are text of the screen: 24 px at least (token --t4).
const LABEL_SIZE = 24

// Side of a cell so that the whole grid fits the measured container.
function cellFor(map, size) {
  const fit = Math.floor(Math.min((size.width - MARGIN) / map.width, (size.height - MARGIN) / map.height))
  return Math.min(MAX_CELL, Math.max(MIN_CELL, fit))
}

// Size of the container, kept up to date. The container is sized by the page
// grid, never by its content, so the canvas cannot make it grow.
function useSize(ref) {
  const [size, setSize] = useState(FALLBACK)
  useEffect(() => {
    const element = ref.current
    if (!element || typeof ResizeObserver === "undefined") return undefined
    const observer = new ResizeObserver(() => {
      if (element.clientWidth > 0 && element.clientHeight > 0) {
        setSize({ width: element.clientWidth, height: element.clientHeight })
      }
    })
    observer.observe(element)
    return () => observer.disconnect()
  }, [ref])
  return size
}

// Public map of the TV screen: the canvas of the map island, read only,
// scaled to fit the area left by the page. No role and no drop handler: no
// pawn can be dragged (pawns jump to their cell), and the region holds no
// control nor focusable element.
export default function TvMapStage({ map, tokens, label }) {
  const frame = useRef(null)
  const size = useSize(frame)
  return (
    <section ref={frame} className="tv-map ds-card" aria-label={label}>
      <MapCanvas map={map} tokens={tokens} cell={cellFor(map, size)} labelSize={LABEL_SIZE} animated={false} />
    </section>
  )
}

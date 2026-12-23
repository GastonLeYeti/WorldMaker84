import { CasedPath, HatchPattern, HitMark, Reticle, TouchedCell } from "./ZoneBoard"
import Pawn from "../../components/combat/Pawn"

const SIDE = 24
const FRAME = `M1.5 1.5h${SIDE - 3}v${SIDE - 3}h${3 - SIDE}z`

// Drawing of each state, made of the very marks of the board.
const SWATCHES = {
  range: <CasedPath d={FRAME} className="zone-range" />,
  aim: <Reticle side={SIDE} />,
  touched: <><TouchedCell x={0} y={0} side={SIDE} /><CasedPath d={FRAME} className="zone-outline" /></>,
  pawn: <><Pawn kind="hostile" size={SIDE} /><HitMark side={SIDE} /></>,
  out: <><defs><HatchPattern id="zone-legend-hatch" /></defs><rect width={SIDE} height={SIDE} fill="url(#zone-legend-hatch)" /></>,
}

export default function ZoneLegend({ labels }) {
  return (
    <ul className="zone-legend" aria-label={labels.title}>
      {Object.entries(SWATCHES).map(([state, drawing]) => (
        <li key={state}>
          <svg className="zone-legend__swatch" width={SIDE} height={SIDE} aria-hidden="true" focusable="false">{drawing}</svg>
          {labels[state]}
        </li>
      ))}
    </ul>
  )
}

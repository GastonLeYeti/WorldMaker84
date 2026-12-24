import Pawn from "../Pawn"
import { CasedPath, HatchPattern, HitMark, ReachableCell, Reticle, TargetMark, TouchedCell } from "./ZoneMarks"

const SIDE = 24
const FRAME = `M1.5 1.5h${SIDE - 3}v${SIDE - 3}h${3 - SIDE}z`

// Drawing of each state, made of the very marks of the board.
const SWATCHES = {
  reach: <ReachableCell x={0} y={0} side={SIDE} />,
  range: <CasedPath d={FRAME} className="zone-range" />,
  target: <><g transform="translate(0 5)"><Pawn kind="hostile" size={SIDE - 5} /></g><TargetMark side={SIDE} /></>,
  aim: <Reticle side={SIDE} />,
  touched: <><TouchedCell x={0} y={0} side={SIDE} /><CasedPath d={FRAME} className="zone-outline" /></>,
  pawn: <><Pawn kind="hostile" size={SIDE} /><HitMark side={SIDE} /></>,
  out: <><defs><HatchPattern id="zone-legend-hatch" /></defs><rect width={SIDE} height={SIDE} fill="url(#zone-legend-hatch)" /></>,
}

// +states+: the ones to list, in order (every mark of an attack by default).
export default function ZoneLegend({ labels, states = ["range", "aim", "touched", "pawn", "out"] }) {
  return (
    <ul className="zone-legend" aria-label={labels.title}>
      {states.map((state) => (
        <li key={state}>
          <svg className="zone-legend__swatch" width={SIDE} height={SIDE} aria-hidden="true" focusable="false">{SWATCHES[state]}</svg>
          {labels[state]}
        </li>
      ))}
    </ul>
  )
}

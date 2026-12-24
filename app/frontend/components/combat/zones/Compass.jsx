import { useId } from "react"
import { DIRECTIONS } from "../../../lib/zoneShapes"
import Pawn from "../Pawn"

// Places of the compass, row by row; the attacker stands in the middle.
const PLACES = ["nw", "n", "ne", "w", null, "e", "sw", "s", "se"]

// The eight directions around the attacker, for a shape thrown from him.
export default function Compass({ direction, onFace, attacker, labels }) {
  const titleId = useId()
  return (
    <>
      <span id={titleId} className="ds-field__label">{labels.direction}</span>
      <div className="zone-compass" role="group" aria-labelledby={titleId}>
        {PLACES.map((name) => name
          ? (
            <button key={name} type="button" className="zone-compass__point" aria-label={labels.directions[name]} aria-pressed={name === direction ? "true" : "false"} onClick={() => onFace(name)}>
              <svg className="ds-icon" viewBox="-12 -12 24 24" aria-hidden="true" focusable="false">
                <path d="M0 8V-8M-6 -2L0 -8L6 -2" transform={`rotate(${DIRECTIONS.findIndex((entry) => entry.name === name) * 45})`} />
              </svg>
            </button>
          )
          : <span key="attacker" className="zone-compass__centre"><Pawn kind={attacker.kind} initial={attacker.name} size={40} /></span>)}
      </div>
    </>
  )
}

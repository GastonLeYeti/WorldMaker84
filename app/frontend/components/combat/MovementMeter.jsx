import { fill } from "../../lib/fill"

// Movement left in the turn, in cells ("2 / 6 cases"). The total comes from the
// server; once nothing is left the state is written, not only coloured.
export default function MovementMeter({ remaining, total, labels }) {
  const text = fill(labels.value, { remaining, total })
  const exhausted = remaining <= 0
  return (
    <div className={`movement-meter${exhausted ? " movement-meter--exhausted" : ""}`}>
      <span className="movement-meter__title">{labels.title}</span>
      <meter className="movement-meter__bar" min="0" max={total} value={remaining} aria-label={`${labels.title} : ${text}`} />
      <span className="movement-meter__value">{text}</span>
      {exhausted && <span className="ds-chip ds-chip--danger">{labels.exhausted}</span>}
    </div>
  )
}

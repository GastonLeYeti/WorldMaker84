import { fill } from "../../lib/fill"

// Hit points as a native <meter> (role meter, value announced) with the figure
// and the state word beside it: the bar never carries the meaning alone. The
// state ("wounded", "critical", "down") is computed by the server.
export default function HpMeter({ current, max, state = null, labels }) {
  const name = fill(labels.hp, { current, max })
  return (
    <span className="hp-meter">
      <meter className={`hp-meter__bar${state ? ` hp-meter__bar--${state}` : ""}`} min="0" max={max} value={current} aria-label={name} />
      <span className="hp-meter__figure">{fill(labels.hp_value, { current, max })}</span>
      {state && <span className={`hp-meter__state hp-meter__state--${state}`}>{labels.states[state]}</span>}
    </span>
  )
}

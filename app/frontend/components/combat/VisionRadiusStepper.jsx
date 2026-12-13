import { plural } from "../../lib/plural"
import Icon from "./Icon"

// Vision radius of a character, in cells, with the game master's override. The
// server computes the radius (base, skill, equipment) and never goes under the
// minimum; +forced+ marks a radius set by hand, and then the computed one stays
// written beside it. The stepper only asks: onChange(next radius).
export default function VisionRadiusStepper({ radius, computed, forced = false, min = 1, onChange, labels }) {
  return (
    <div className="vision-radius" role="group" aria-label={labels.title}>
      <span className="vision-radius__title">{labels.title}</span>
      <div className="vision-radius__control">
        <button type="button" className="ds-icon-button" aria-label={labels.decrease} disabled={radius <= min} onClick={() => onChange(radius - 1)}>
          <Icon name="minus" />
        </button>
        <output className="vision-radius__value" aria-live="polite">
          {plural(labels.value, radius)}
        </output>
        <button type="button" className="ds-icon-button" aria-label={labels.increase} onClick={() => onChange(radius + 1)}>
          <Icon name="plus" />
        </button>
      </div>
      <p className="vision-radius__notes">
        {forced && <span className="ds-chip ds-chip--accent">{labels.forced}</span>}
        {forced && computed != null && <span className="vision-radius__computed">{plural(labels.computed, computed)}</span>}
        {radius <= min && <span className="vision-radius__computed">{plural(labels.minimum, min)}</span>}
      </p>
    </div>
  )
}

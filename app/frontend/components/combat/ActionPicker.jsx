import { fill } from "../../lib/fill"
import { plural } from "../../lib/plural"

// The weapons and spells the acting character can use now: name, type of range,
// roll formula. An unavailable one stays visible, dimmed by a dashed outline,
// with the reason written ("no target in range"); the server gives the reason.
//   actions: [{ id, name, rangeType: "targeted" | "area", range, formula, unavailableReason? }]
export default function ActionPicker({ actions, selectedId, onSelect, labels }) {
  return (
    <section className="action-picker ds-plane ds-e2" aria-labelledby="action-picker-title">
      <h2 id="action-picker-title" className="action-picker__title">
        {labels.title}
      </h2>
      {actions.length === 0 ? (
        <p className="action-picker__empty">{labels.empty}</p>
      ) : (
        <ul className="action-picker__list">
          {actions.map((action) => (
            <li key={action.id}>
              <Choice action={action} selected={action.id === selectedId} onSelect={onSelect} labels={labels} />
            </li>
          ))}
        </ul>
      )}
    </section>
  )
}

function Choice({ action, selected, onSelect, labels }) {
  const { id, name, rangeType, range, formula, unavailableReason } = action
  const reasonId = `action-picker-reason-${id}`
  return (
    <>
      <button
        type="button"
        className="action-picker__choice"
        aria-pressed={selected ? "true" : "false"}
        aria-describedby={unavailableReason ? reasonId : undefined}
        disabled={Boolean(unavailableReason)}
        onClick={() => onSelect(id)}
      >
        <span className="action-picker__name">{name}</span>
        <span className="action-picker__facts">
          <span className="ds-chip">{labels[rangeType]}</span>
          {range != null && <span>{plural(labels.range, range)}</span>}
          <span className="action-picker__formula">{fill(labels.formula, { formula })}</span>
        </span>
      </button>
      {unavailableReason && (
        <p id={reasonId} className="action-picker__reason">
          {unavailableReason}
        </p>
      )}
    </>
  )
}

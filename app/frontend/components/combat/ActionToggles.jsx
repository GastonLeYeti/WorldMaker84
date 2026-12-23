import { useId } from "react"

// Server keys of the three actions of a turn, with their request field.
const ACTIONS = [
  ["action", "action_used"],
  ["bonus_action", "bonus_action_used"],
  ["reaction", "reaction_used"],
]

// The action, bonus action and reaction of a participant as three real
// checkboxes: checked = used. The values come from the server; a change asks
// the server (+onChange(field, used)+), which answers the new state. The
// state is the box and its word, never a colour alone.
//   actions: { action, bonus_action, reaction }  (true = used)
export default function ActionToggles({ actions, labels, onChange, disabled = false, legend }) {
  const prefix = useId()
  return (
    <fieldset className="action-toggles">
      <legend className="action-toggles__legend">{legend ?? labels.actions_title}</legend>
      {ACTIONS.map(([key, field]) => {
        const id = `${prefix}-${key}`
        const used = Boolean(actions?.[key])
        return (
          <div key={key} className="action-toggles__item">
            <input id={id} type="checkbox" className="action-toggles__box" checked={used} disabled={disabled} onChange={(event) => onChange(field, event.target.checked)} />
            <label htmlFor={id} className="action-toggles__label">
              {labels[key]}{" "}
              <span className="action-toggles__state">{used ? labels.used : labels.available}</span>
            </label>
          </div>
        )
      })}
    </fieldset>
  )
}

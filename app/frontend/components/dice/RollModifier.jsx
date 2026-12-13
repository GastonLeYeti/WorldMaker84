import { signed } from "./diceRules"

// Signed modifier of the roll (characteristic, object, cover...) with two real
// buttons. The bounds, when given, are the caller's; the server validates.
export default function RollModifier({ value, onChange, min = -Infinity, max = Infinity, labels }) {
  const text = labels.modifier
  return (
    <div className="dice-modifier">
      <span id="dice-modifier-label" className="ds-field__label">{text.label}</span>
      <div className="dice-modifier__stepper" role="group" aria-labelledby="dice-modifier-label">
        <button type="button" className="ds-icon-button dice-composer__step" aria-label={text.decrease} disabled={value <= min} onClick={() => onChange(value - 1)}>
          <span aria-hidden="true">−</span>
        </button>
        <span className="dice-modifier__value">{signed(value)}</span>
        <button type="button" className="ds-icon-button dice-composer__step" aria-label={text.increase} disabled={value >= max} onClick={() => onChange(value + 1)}>
          <span aria-hidden="true">+</span>
        </button>
      </div>
    </div>
  )
}

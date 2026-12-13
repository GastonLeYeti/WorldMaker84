import { useId, useState } from "react"
import { fill } from "../../lib/fill"
import { MAX_DICE, parsePhysicalValues } from "./diceRules"

// Entry of a physical roll: one value per die thrown, in the order of the
// formula. More than 10 dice are refused here and by the server.
export default function PhysicalRollEntry({ types, onSubmit, labels, serverError = null }) {
  const text = labels.physical
  const id = useId()
  const [raw, setRaw] = useState("")
  const [touched, setTouched] = useState(false)
  const tooMany = types.length > MAX_DICE
  const parsed = types.length === 0 ? { error: { code: "no_dice" } } : parsePhysicalValues(raw, types)
  const error = tooMany ? parsed.error : touched || raw ? parsed.error : null
  const message = error ? fill(text[error.code], error) : serverError

  const submit = (event) => {
    event.preventDefault()
    setTouched(true)
    if (!parsed.error) onSubmit(parsed.values)
  }

  return (
    <form className="dice-physical" onSubmit={submit} noValidate>
      <h3 className="dice-section-title">{text.title}</h3>
      <div className="ds-field">
        <label className="ds-field__label" htmlFor={`${id}-values`}>{text.label}</label>
        <input
          id={`${id}-values`}
          className="ds-field__input"
          type="text"
          inputMode="numeric"
          autoComplete="off"
          value={raw}
          aria-invalid={message ? "true" : undefined}
          aria-describedby={`${id}-hint${message ? ` ${id}-error` : ""}`}
          onChange={(e) => setRaw(e.target.value)}
        />
        <p id={`${id}-hint`} className="ds-field__hint">{fill(text.hint, { example: "15, 4, 2" })}</p>
        {message && <p id={`${id}-error`} className="ds-field__error" role="alert">{message}</p>}
      </div>
      <button type="submit" className="ds-button ds-button--primary" disabled={tooMany || types.length === 0}>{text.submit}</button>
    </form>
  )
}

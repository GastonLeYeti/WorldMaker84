import { useRef, useState } from "react"
import { normalizeReadableId } from "../../lib/guestList"
import Feedback from "./Feedback"

const HINT_ID = "party-guests-invite-hint"
const FAILURE_ID = "party-guests-invite-failure"

// Invitation by readable identifier. `onInvite(readableId)` resolves the
// message of the refusal, or null once the invitation is sent. On a refusal
// what was typed stays, marked invalid; the focus never leaves the field.
export default function InviteForm({ labels, disabled, fullId, onInvite }) {
  const [value, setValue] = useState("")
  const [failure, setFailure] = useState("")
  const input = useRef(null)

  const submit = async (event) => {
    event.preventDefault()
    const readableId = normalizeReadableId(value)
    const refusal = readableId === "" ? labels.blank : await onInvite(readableId)
    if (refusal === undefined) return
    setFailure(refusal ?? "")
    if (refusal === null) setValue("")
    input.current?.focus()
  }

  const type = (event) => {
    setValue(event.target.value)
    setFailure("")
  }

  return (
    <form className="party-guests__invite" onSubmit={submit} noValidate data-slide="invite">
      <div className="ds-field">
        <label className="ds-field__label" htmlFor="party-guests-invite">{labels.field_label}</label>
        <div className="party-guests__invite-line">
          <input
            ref={input}
            id="party-guests-invite"
            className="ds-field__input ds-tabular"
            type="text"
            value={value}
            onChange={type}
            disabled={disabled}
            autoComplete="off"
            autoCapitalize="characters"
            spellCheck={false}
            aria-invalid={failure ? true : undefined}
            aria-describedby={[HINT_ID, FAILURE_ID, disabled && fullId].filter(Boolean).join(" ")}
          />
          <button type="submit" className="ds-button ds-button--primary" disabled={disabled}>{labels.invite}</button>
        </div>
        <p id={HINT_ID} className="ds-field__hint">{labels.field_hint}</p>
      </div>
      <Feedback failure={failure} failureId={FAILURE_ID} />
    </form>
  )
}

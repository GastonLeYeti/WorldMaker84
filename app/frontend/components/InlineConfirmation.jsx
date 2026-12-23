import { useEffect, useRef } from "react"

// Inline confirmation of a destructive action: nothing is sent before the
// game master confirms. Focus moves to "cancel", the safe answer.
export default function InlineConfirmation({ id, text, confirmLabel, cancelLabel, onConfirm, onCancel, busy }) {
  const cancel = useRef(null)
  useEffect(() => cancel.current?.focus(), [])
  return (
    <div className="inline-confirm" role="group" aria-labelledby={id}>
      <p id={id} className="inline-confirm__text">{text}</p>
      <div className="inline-confirm__actions">
        <button type="button" className="ds-button ds-button--danger" onClick={onConfirm} disabled={busy}>{confirmLabel}</button>
        <button type="button" ref={cancel} className="ds-button ds-button--tertiary" onClick={onCancel}>{cancelLabel}</button>
      </div>
    </div>
  )
}

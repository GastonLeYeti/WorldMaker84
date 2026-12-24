import { useEffect, useId, useRef, useState } from "react"
import { formatDay, formatTime } from "../lib/planningDates"
import { fill } from "../lib/fill"

function CloseIcon() {
  return (
    <svg className="ds-icon" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round" aria-hidden="true" focusable="false">
      <path d="m6 6 12 12M18 6 6 18" />
    </svg>
  )
}

// Shown to the game master who picks "absent" on a session he leads: cancel
// the session, or keep it without him. A modal e3 <dialog> (focus trapped and
// Escape handled by the browser). Closing it changes nothing.
// +onKeep+ and +onCancelSession+ resolve with the error text to show, or
// nothing when done: the popup then closes. +onClosed+ runs once it is closed,
// whatever the way: only then does the page take the focus back.
export default function PlanningCancelPopup({ session, labels, onKeep, onCancelSession, onClosed }) {
  const id = useId()
  const dialogRef = useRef(null)
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState("")

  useEffect(() => {
    const dialog = dialogRef.current
    if (!dialog.open) dialog.showModal()
  }, [])

  // The buttons stay focusable while a request runs, so the focus never leaves the popup.
  const run = async (action) => {
    if (busy) return
    setBusy(true)
    setError("")
    const failure = await action()
    if (!failure) return dialogRef.current?.close()
    setBusy(false)
    setError(failure)
  }

  const holdWhileBusy = (event) => {
    if (busy) event.preventDefault()
  }

  const close = () => {
    if (!busy) dialogRef.current.close()
  }

  const when = { party: session.party.name, date: formatDay(session.starts_at), time: formatTime(session.starts_at) }

  return (
    <dialog ref={dialogRef} className="ds-popup" aria-labelledby={`${id}-title`} aria-describedby={`${id}-text`} aria-modal="true" onCancel={holdWhileBusy} onClose={onClosed}>
      <div className="planning-cancel__head">
        <h2 id={`${id}-title`} className="ds-popup__title">{labels.cancel_title}</h2>
        <button type="button" className="ds-icon-button" aria-label={labels.cancel_close} aria-disabled={busy} onClick={close}>
          <CloseIcon />
        </button>
      </div>
      <div className="ds-popup__body">
        <div id={`${id}-text`} className="planning-cancel__text">
          <p className="planning-cancel__when">{fill(labels.cancel_when, when)}</p>
          <p>{labels.cancel_choice}</p>
        </div>
        <p className="ds-popup__alert" role="alert">{error}</p>
        <div className="ds-popup__actions">
          <button type="button" className="ds-button ds-button--secondary" aria-disabled={busy} onClick={() => run(onKeep)}>{labels.cancel_keep}</button>
          <button type="button" className="ds-button ds-button--danger" aria-disabled={busy} onClick={() => run(onCancelSession)}>{labels.cancel_confirm}</button>
        </div>
      </div>
    </dialog>
  )
}

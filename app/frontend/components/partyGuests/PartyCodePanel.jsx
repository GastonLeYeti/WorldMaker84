import { useEffect, useRef, useState } from "react"
import { refusalMessage } from "../../lib/partyGuestRequests"
import InlineConfirmation from "../InlineConfirmation"
import Feedback from "./Feedback"

const TITLE_ID = "party-guests-code-title"

// Shareable code of the party: shown, copied, replaced, revoked. The code is
// read from its own route and never written in the page by the server.
export default function PartyCodePanel({ labels, requests }) {
  const [state, setState] = useState("loading") // loading | unreadable | ready
  const [code, setCode] = useState(null)
  const [confirming, setConfirming] = useState(null) // null | "regenerate" | "revoke"
  const [feedback, setFeedback] = useState({})
  const [busy, setBusy] = useState(false)
  const heading = useRef(null)
  const triggers = useRef({})

  const showReading = (result) => {
    setState(result.ok ? "ready" : "unreadable")
    setCode(result.data?.code ?? null)
  }

  useEffect(() => {
    let left = false
    requests.readCode().then((result) => left || showReading(result))
    return () => { left = true }
  }, [requests])

  const retry = async () => {
    heading.current?.focus()
    showReading(await requests.readCode())
  }

  // Runs a mutation; the control that was activated disappears, so the focus
  // goes to the heading of the section, a stable element.
  const run = async (request, nextCode, notice) => {
    if (busy) return
    setBusy(true)
    setFeedback({})
    const result = await request()
    setBusy(false)
    setConfirming(null)
    if (result.ok) setCode(nextCode(result.data))
    setFeedback(result.ok ? { notice } : { failure: refusalMessage(result, labels) })
    heading.current?.focus()
  }

  const issue = (notice) => run(requests.issueCode, (data) => data.code, notice)
  const actions = {
    regenerate: { text: labels.confirm_regenerate, label: labels.code_regenerate, run: () => issue(labels.code_regenerated) },
    revoke: { text: labels.confirm_revoke, label: labels.code_revoke, run: () => run(requests.revokeCode, () => null, labels.code_revoked) },
  }

  const copy = async () => {
    setFeedback({})
    try {
      await navigator.clipboard.writeText(code)
      setFeedback({ notice: labels.code_copied })
    } catch {
      setFeedback({ failure: labels.code_copy_failed })
    }
  }

  const ask = (kind) => {
    setFeedback({})
    setConfirming(kind)
  }

  const cancel = () => {
    const kind = confirming
    setConfirming(null)
    setTimeout(() => triggers.current[kind]?.focus())
  }

  const trigger = (kind, variant) => (
    <button type="button" ref={(node) => { triggers.current[kind] = node }} className={`ds-button ds-button--${variant}`} onClick={() => ask(kind)}>
      {actions[kind].label}
    </button>
  )

  return (
    <section className="party-guests__section" aria-labelledby={TITLE_ID} data-slide="code">
      <h3 id={TITLE_ID} ref={heading} tabIndex={-1} className="party-guests__section-title">{labels.code_title}</h3>
      <p className="party-guests__hint">{labels.code_hint}</p>

      {state === "loading" && <p className="party-guests__hint">{labels.code_loading}</p>}
      {state === "unreadable" && (
        <div className="party-guests__actions">
          <p className="party-guests__failure">{labels.code_unreadable}</p>
          <button type="button" className="ds-button ds-button--secondary" onClick={retry}>{labels.code_retry}</button>
        </div>
      )}
      {state === "ready" && !code && (
        <div className="party-guests__actions">
          <p className="party-guests__hint">{labels.code_none}</p>
          <button type="button" className="ds-button ds-button--secondary" onClick={() => issue(labels.code_generated)}>{labels.code_generate}</button>
        </div>
      )}
      {state === "ready" && code && (
        <>
          <p key={code} className="party-guests__code ds-tabular">{code}</p>
          {confirming ? (
            <InlineConfirmation id="party-guests-code-confirm" text={actions[confirming].text} confirmLabel={actions[confirming].label}
              cancelLabel={labels.cancel} busy={busy} onConfirm={actions[confirming].run} onCancel={cancel} />
          ) : (
            <div className="party-guests__actions">
              <button type="button" className="ds-button ds-button--secondary" onClick={copy}>{labels.code_copy}</button>
              {trigger("regenerate", "secondary")}
              {trigger("revoke", "danger")}
            </div>
          )}
        </>
      )}
      <Feedback {...feedback} />
    </section>
  )
}

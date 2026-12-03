import { useCallback, useEffect, useRef, useState } from "react"
import { defaultCable } from "./usePartyChannel"

const DATE_FORMAT = new Intl.DateTimeFormat("fr-FR", {
  day: "numeric",
  month: "long",
  year: "numeric",
  hour: "2-digit",
  minute: "2-digit",
})

// CSRF token of the page, sent with every mutation.
function csrfToken() {
  return document.querySelector('meta[name="csrf-token"]')?.content || ""
}

// Sends a mutation over HTTP; resolves `{ ok, body }`, never rejects.
async function mutate(method, path) {
  try {
    const response = await fetch(path, {
      method,
      credentials: "same-origin",
      headers: { "X-CSRF-Token": csrfToken(), Accept: "application/json" },
    })
    if (!response.ok) return { ok: false }
    const text = await response.text()
    return { ok: true, body: text ? JSON.parse(text) : null }
  } catch {
    return { ok: false }
  }
}

// Reads the state of the link: `{ active, expires_at }`, or null when unreadable.
async function readState(path) {
  try {
    const response = await fetch(path, { credentials: "same-origin", headers: { Accept: "application/json" } })
    return response.ok ? await response.json() : null
  } catch {
    return null
  }
}

// Deadline in the local date and time, with the instant in `dateTime`.
function Deadline({ iso, label }) {
  return (
    <p className="tv-mode__deadline">
      {label}{" "}
      <time dateTime={iso}>{DATE_FORMAT.format(new Date(iso))}</time>
    </p>
  )
}

// Receive-only subscription to the TvChannel of the game master: calls
// `onEndingSoon` when the server says the link ends within the hour and can
// be extended (`onEndingSoon` must be stable). The browser decides nothing.
function useEndingSoon(partyId, createCable, onEndingSoon) {
  useEffect(() => {
    const consumer = createCable ? createCable() : defaultCable()
    const subscription = consumer.subscriptions.create(
      { channel: "TvChannel", party_id: partyId },
      { received: (data) => data?.event === "tv_ending_soon" && data.extendable === true && onEndingSoon() },
    )
    return () => {
      subscription.unsubscribe()
      if (createCable) consumer.disconnect()
    }
  }, [partyId, createCable, onEndingSoon])
}

// Inline confirmation of a destructive action: nothing is sent before the
// game master confirms. Focus moves to "cancel", the safe answer.
function Confirmation({ id, text, labels, onConfirm, onCancel, busy }) {
  const cancel = useRef(null)
  useEffect(() => cancel.current?.focus(), [])
  return (
    <div className="tv-mode__confirm" role="group" aria-labelledby={id}>
      <p id={id} className="tv-mode__confirm-text">{text}</p>
      <div className="tv-mode__actions">
        <button type="button" className="ds-button ds-button--danger" onClick={onConfirm} disabled={busy}>{labels.confirm}</button>
        <button type="button" ref={cancel} className="ds-button ds-button--tertiary" onClick={onCancel}>{labels.cancel}</button>
      </div>
    </div>
  )
}

// "Mode TV" block of the game master's Partie tab. The server decides: the
// block reads the state of the link, asks the actions over HTTP (CSRF) and
// shows the answers. The full link only exists in the answer of an opening or
// a regeneration (the secret is stored hashed): after a reload only the state
// and the deadline are known.
export default function TvModeBlock({ partyId, labels, createCable }) {
  const base = `/parties/${partyId}/tv_link`
  const [state, setState] = useState("loading") // loading | inactive | active
  const [url, setUrl] = useState(null)
  const [expiresAt, setExpiresAt] = useState(null)
  const [confirming, setConfirming] = useState(null) // null | "cut" | "regenerate"
  const [endingSoon, setEndingSoon] = useState(false)
  const [notice, setNotice] = useState("")
  const [failure, setFailure] = useState("")
  const [busy, setBusy] = useState(false)
  const triggers = useRef({})
  const heading = useRef(null)

  useEffect(() => {
    let cancelled = false
    readState(base).then((data) => {
      if (cancelled) return
      if (data?.active) {
        setExpiresAt(data.expires_at)
        setState("active")
      } else {
        setState("inactive")
        if (!data) setFailure(labels.error)
      }
    })
    return () => {
      cancelled = true
    }
  }, [base, labels.error])

  useEndingSoon(partyId, createCable, useCallback(() => setEndingSoon(true), []))

  const showLink = (body) => {
    setUrl(body.url)
    setExpiresAt(body.expires_at)
    setState("active")
    setEndingSoon(false)
  }

  // Runs a request: `onSuccess(body)` on success, the error label otherwise.
  const run = async (method, path, onSuccess) => {
    setBusy(true)
    setFailure("")
    setNotice("")
    const result = await mutate(method, path)
    setBusy(false)
    setConfirming(null)
    // The control that was activated disappears: focus goes to the block heading, a stable element.
    setTimeout(() => heading.current?.focus())
    if (result.ok) onSuccess(result.body)
    else setFailure(labels.error)
  }

  const open = () => run("POST", base, showLink)
  const regenerate = () => run("POST", `${base}/regenerate`, showLink)
  const extend = () =>
    run("POST", `${base}/extend`, (body) => {
      setExpiresAt(body.expires_at)
      setEndingSoon(false)
    })
  const cut = () =>
    run("DELETE", base, () => {
      setUrl(null)
      setExpiresAt(null)
      setEndingSoon(false)
      setState("inactive")
    })

  const copy = async () => {
    setFailure("")
    try {
      await navigator.clipboard.writeText(url)
      setNotice(labels.copied)
    } catch {
      setNotice("")
      setFailure(labels.error)
    }
  }

  const ask = (kind) => {
    setNotice("")
    setFailure("")
    setConfirming(kind)
  }
  const cancel = () => {
    const trigger = triggers.current[confirming]
    setConfirming(null)
    setTimeout(() => trigger?.focus())
  }

  return (
    <div className="tv-mode">
      <h2 id="tv-mode-title" ref={heading} tabIndex={-1} className="tv-mode__title">{labels.title}</h2>

      <div className="tv-mode__alert" role="alert">
        {endingSoon && (
          <div className="tv-mode__ending">
            <p className="tv-mode__ending-text">{labels.ending_soon}</p>
            <div className="tv-mode__actions">
              <button type="button" className="ds-button ds-button--primary" onClick={extend} disabled={busy}>{labels.extend_yes}</button>
              <button type="button" className="ds-button ds-button--tertiary" onClick={() => setEndingSoon(false)}>{labels.extend_no}</button>
            </div>
          </div>
        )}
      </div>

      {state === "inactive" && (
        <div className="tv-mode__actions">
          <button type="button" className="ds-button ds-button--primary" onClick={open} disabled={busy}>{labels.open}</button>
        </div>
      )}

      {state === "active" && (
        <>
          {url ? <p className="tv-mode__url">{url}</p> : <p className="tv-mode__active">{labels.active}</p>}
          <Deadline iso={expiresAt} label={labels.expires} />
          <div className="tv-mode__actions">
            {url && (
              <>
                <button type="button" className="ds-button ds-button--secondary" onClick={copy}>{labels.copy}</button>
                <a className="ds-button ds-button--secondary" href={url} target="_blank" rel="noopener noreferrer">{labels.open_screen}</a>
              </>
            )}
            <button type="button" ref={(node) => (triggers.current.regenerate = node)} className="ds-button ds-button--secondary" onClick={() => ask("regenerate")} disabled={busy}>{labels.regenerate}</button>
            <button type="button" ref={(node) => (triggers.current.cut = node)} className="ds-button ds-button--danger" onClick={() => ask("cut")} disabled={busy}>{labels.cut}</button>
          </div>
          {confirming && (
            <Confirmation
              id="tv-mode-confirm"
              text={confirming === "cut" ? labels.confirm_cut : labels.confirm_regenerate}
              labels={labels}
              busy={busy}
              onConfirm={confirming === "cut" ? cut : regenerate}
              onCancel={cancel}
            />
          )}
        </>
      )}

      <p className="tv-mode__notice" role="status">{notice}</p>
      <p className="tv-mode__error" role="alert">{failure}</p>
    </div>
  )
}

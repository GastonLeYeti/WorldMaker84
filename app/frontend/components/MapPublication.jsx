import { useEffect, useRef, useState } from "react"
import { requestPublication } from "../lib/publishMap"

// Publication state of the map, shown to the game master only: a status badge
// (the word carries the meaning) and, until the map is published, the
// « Publier aux joueurs » button with its consequence written beside it. The
// server decides; the island only shows what it answered.
export default function MapPublication({ partyId, initiallyPublished, labels }) {
  const [published, setPublished] = useState(Boolean(initiallyPublished))
  const [failed, setFailed] = useState(false)
  const submitting = useRef(false)
  const badge = useRef(null)
  const justPublished = useRef(false)

  // The button vanishes on success: focus moves to the badge, which names the new state.
  useEffect(() => {
    if (published && justPublished.current) badge.current?.focus()
  }, [published])

  async function publish() {
    if (submitting.current) return
    submitting.current = true
    setFailed(false)
    const accepted = await requestPublication(partyId)
    submitting.current = false
    if (accepted) {
      justPublished.current = true
      setPublished(true)
    } else {
      setFailed(true)
    }
  }

  const text = published ? labels.published : labels.unpublished
  return (
    <div className="map-publication">
      <div role="status">
        <span ref={badge} tabIndex={-1} className={`ds-status-badge${published ? " ds-status-badge--success" : " ds-status-badge--accent"}`}>
          {text}
        </span>
      </div>
      {!published && (
        <div className="map-publication__action">
          <button type="button" className="ds-button ds-button--primary" aria-describedby="map-publication-consequence" onClick={publish}>
            {labels.action}
          </button>
          <p id="map-publication-consequence" className="map-publication__consequence">
            {labels.consequence}
          </p>
        </div>
      )}
      {failed && (
        <p role="alert" className="map-island__alert">
          {labels.failed}
        </p>
      )}
    </div>
  )
}

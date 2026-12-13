import { useEffect, useState } from "react"
import Icon from "./Icon"

// Discreet "Reconnecting…" notice of the HUD. Shown only once the connection
// has been down longer than +delayMs+ (one second): a change of tab reconnects
// the channel and must not flash. role="status", polite.
export default function ReconnectIndicator({ connected, delayMs = 1000, labels }) {
  const [late, setLate] = useState(false)
  useEffect(() => {
    if (connected) return undefined
    const timer = setTimeout(() => setLate(true), delayMs)
    return () => {
      clearTimeout(timer)
      setLate(false)
    }
  }, [connected, delayMs])

  return (
    <div role="status" className="reconnect-indicator-region">
      {!connected && late && (
        <span className="reconnect-indicator ds-plane ds-e1">
          <Icon name="refresh" />
          {labels.label}
        </span>
      )}
    </div>
  )
}

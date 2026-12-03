import { useEffect, useState } from "react"
import { createConsumer } from "@rails/actioncable"

// The secret of the link is what follows the last "-" of the page address.
function secretOfAddress() {
  return window.location.pathname.split("-").pop()
}

// Consumer of the screen: the secret travels in the query of the cable URL
// (never in a header nor a cookie), as the server expects.
function defaultCable() {
  return createConsumer(`/cable?tv_secret=${encodeURIComponent(secretOfAddress())}`)
}

// Receive-only subscription to the TvChannel of +partyId+. Returns whether the
// "ending soon" signal is on. When the server closes the subscription (expiry,
// cut, new link, party closed) the page reloads its own address, so that the
// server answers the common not-found page: nothing of the party stays on
// screen. The client decides nothing.
function useTvChannel(partyId, createCable) {
  const [endingSoon, setEndingSoon] = useState(false)

  useEffect(() => {
    const consumer = createCable ? createCable() : defaultCable()
    let leaving = false
    const reload = () => {
      if (!leaving) window.location.reload()
    }
    const subscription = consumer.subscriptions.create(
      { channel: "TvChannel", party_id: partyId },
      {
        received: (data) => {
          if (data?.event === "tv_ending_soon") setEndingSoon(true)
          if (data?.event === "tv_extended") setEndingSoon(false)
        },
        disconnected: reload,
        rejected: reload,
      },
    )

    return () => {
      leaving = true
      subscription.unsubscribe()
      consumer.disconnect()
    }
  }, [partyId, createCable])

  return endingSoon
}

// Public page of the TV screen: strict reading, no control. The status region
// is always present so that assistive technologies announce the banner when
// it appears; the banner holds a text only (only the game master extends).
export default function TvScreen({ partyId, labels, createCable }) {
  const endingSoon = useTvChannel(partyId, createCable)

  return (
    <div className="tv-screen">
      <div className="tv-screen__status" role="status">
        {endingSoon && <p className="tv-screen__ending-soon">{labels.ending_soon}</p>}
      </div>
    </div>
  )
}

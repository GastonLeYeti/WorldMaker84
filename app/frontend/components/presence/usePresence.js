import { useEffect, useState } from "react"
import { defaultCable } from "../usePartyChannel"

// Receive-only subscription to the PartyChannel; keeps the presence of the
// table as the server tells it: `{ members, tv_connected }` from the initial
// state, then from each presence_changed. Starts from +initial+ (the presence
// rendered with the page), null without it.
export function usePresence(partyId, createCable, initial = null) {
  const [presence, setPresence] = useState(initial)

  useEffect(() => {
    const consumer = createCable ? createCable() : defaultCable()
    const subscription = consumer.subscriptions.create({ channel: "PartyChannel", party_id: partyId }, {
      received: (data) => {
        if (data?.event === "initial_state" && data.presence) setPresence(data.presence)
        if (data?.event === "presence_changed") setPresence({ members: data.members, tv_connected: data.tv_connected })
      },
    })
    return () => {
      subscription.unsubscribe()
      if (createCable) consumer.disconnect()
    }
  }, [partyId, createCable])

  return presence
}

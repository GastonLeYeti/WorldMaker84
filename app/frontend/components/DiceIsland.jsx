import { useCallback, useEffect, useState } from "react"
import { fetchHistory, requestRoll, toEntry } from "../lib/diceRequests"
import DicePopup from "./dice/DicePopup"
import { defaultCable } from "./usePartyChannel"

// Adds the events not yet known to a history kept newest first (ids grow with time).
function merge(list, events) {
  const known = new Set(list.map((entry) => entry.id))
  const fresh = events.filter((event) => !known.has(event.id)).map(toEntry)
  return [...fresh, ...list].sort((a, b) => b.id - a.id)
}

// Receive-only subscription to the dice events of the table.
function useDiceChannel(partyId, createCable, onEvent) {
  useEffect(() => {
    const consumer = createCable ? createCable() : defaultCable()
    const subscription = consumer.subscriptions.create({ channel: "PartyChannel", party_id: partyId }, {
      received: (data) => { if (data?.event === "dice_rolled") onEvent(data) },
    })
    return () => {
      subscription.unsubscribe()
      if (createCable) consumer.disconnect()
    }
  }, [partyId, createCable, onEvent])
}

// Opens the popup on any click of an element [data-dice-open] of the page.
function useOpenRequests() {
  const [count, setCount] = useState(0)
  useEffect(() => {
    const onClick = (event) => { if (event.target.closest?.("[data-dice-open]")) setCount((n) => n + 1) }
    document.addEventListener("click", onClick)
    return () => document.removeEventListener("click", onClick)
  }, [])
  return count
}

// Dice island of a party page: the popup wired to the real roll. The server
// draws every die; this island sends the composition over HTTP (CSRF), shows
// what the server answered and listens to the table's rolls on the channel
// (receive only).
export default function DiceIsland({ partyId, labels, createCable }) {
  const [history, setHistory] = useState([])
  const openRequests = useOpenRequests()
  const add = useCallback((event) => setHistory((list) => merge(list, [event])), [])

  useEffect(() => {
    let cancelled = false
    fetchHistory(partyId).then((events) => { if (!cancelled) setHistory((list) => merge(list, events)) })
    return () => { cancelled = true }
  }, [partyId])
  useDiceChannel(partyId, createCable, add)

  const roll = useCallback((request) => requestRoll(partyId, request), [partyId])
  return <DicePopup labels={labels} onRoll={roll} history={history} openRequests={openRequests} />
}

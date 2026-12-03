import { useEffect, useReducer, useRef } from "react"
import { createConsumer } from "@rails/actioncable"

const INITIAL = { map: null, tokens: [], ready: false }

// State of the map as the server tells it. The browser holds no rule: it
// stores what the channel sends and nothing else.
function reduce(state, data) {
  switch (data?.event) {
    case "initial_state":
      return { map: data.map ?? null, tokens: data.tokens ?? [], ready: true }
    case "token_moved":
      return { ...state, tokens: state.tokens.map((t) => (t.id === data.token_id ? { ...t, x: data.x, y: data.y } : t)) }
    case "map_updated":
    case "map_published":
      return { ...state, map: data.map ?? null }
    default:
      return state
  }
}

// One consumer for the whole page: the socket outlives the island, so
// switching tabs through the turbo-frame never reopens the connection.
let sharedConsumer = null
export function defaultCable() {
  sharedConsumer ??= createConsumer()
  return sharedConsumer
}

// Receive-only subscription to the PartyChannel of +partyId+. Returns the
// state `{ map, tokens, ready }` (`ready`: the initial state has arrived),
// `applyMove` (applies a message answered by the server over HTTP, same shape
// as the broadcast one) and `refresh` (subscribes again, so that the server
// sends a fresh initial state: pawns included).
//
// map_published carries the map only, not the pawns: the island subscribes
// again, so that the server sends a fresh initial state through the
// projection of the role (pawns included) and the client computes no
// visibility.
export function usePartyChannel(partyId, role, createCable) {
  const [state, dispatch] = useReducer(reduce, INITIAL)
  const refreshRef = useRef(() => {})

  useEffect(() => {
    const consumer = createCable ? createCable() : defaultCable()
    const identifier = { channel: "PartyChannel", party_id: partyId }
    let subscription = null

    const subscribe = () => {
      subscription = consumer.subscriptions.create(identifier, {
        received: (data) => {
          dispatch(data)
          if (data?.event === "map_published" && role !== "gm") resubscribe()
        },
      })
    }
    const resubscribe = () => {
      subscription.unsubscribe()
      subscribe()
    }
    subscribe()
    refreshRef.current = resubscribe

    return () => {
      subscription.unsubscribe()
      if (createCable) consumer.disconnect()
    }
  }, [partyId, role, createCable])

  return { ...state, applyMove: dispatch, refresh: () => refreshRef.current() }
}

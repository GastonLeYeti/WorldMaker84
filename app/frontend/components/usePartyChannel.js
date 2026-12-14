import { useEffect, useReducer, useRef } from "react"
import { createConsumer } from "@rails/actioncable"

const INITIAL = { map: null, tokens: [], ready: false, mineIds: [], fogMemory: true, vision: [] }

// Ids of the pawns the server flagged as the user's own.
const ownIds = (tokens) => tokens.filter((token) => token.mine === true).map((token) => token.id)

// State of the map as the server tells it. The browser holds no rule: it
// stores what the channel sends and nothing else.
function reduce(state, data) {
  switch (data?.event) {
    case "initial_state":
      return {
        map: data.map ?? null,
        tokens: data.tokens ?? [],
        ready: true,
        mineIds: ownIds(data.tokens ?? []),
        fogMemory: data.fog_memory !== false,
        vision: data.vision ?? [],
      }
    // Answers of the server to the settings of the game master (HTTP), same
    // shape as the answers: the state shows what the server accepted.
    case "fog_memory_set":
      return { ...state, fogMemory: data.fog_memory }
    case "vision_updated":
      return { ...state, vision: state.vision.map((entry) => (entry.id === data.vision.id ? data.vision : entry)) }
    case "fog_updated":
      // The shared state holds no `mine`: the pawns the user owns are remembered.
      return {
        ...state,
        map: data.map ?? null,
        tokens: (data.tokens ?? []).map((token) => ({ ...token, mine: state.mineIds.includes(token.id) })),
      }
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

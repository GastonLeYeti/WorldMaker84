import { useEffect, useReducer, useRef } from "react"
import { createConsumer } from "@rails/actioncable"

const INITIAL = { map: null, tokens: [], ready: false, mineIds: [], fogMemory: true, vision: [], combat: null, me: null, creatureTokens: [], shownAim: null }

// Ids of the pawns the server flagged as the user's own.
const ownIds = (tokens) => tokens.filter((token) => token.mine === true).map((token) => token.id)

// Own values of a player in +combat+: the ones the message carries, else the
// last known ones while his participant still fights; none without combat.
function ownValues(previous, combat) {
  if (!combat) return null
  if (combat.me) return combat.me
  const fighting = previous && (combat.participants ?? []).some((entry) => entry.id === previous.participant_id)
  return fighting ? previous : null
}

// The aim shown to the game master stays until the turn passes or the combat ends.
function aimOfTurn(aim, combat) {
  const current = combat?.participants.find((participant) => participant.current)
  return aim && current?.id === aim.participant_id ? aim : null
}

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
        combat: data.combat ?? null,
        me: data.combat?.me ?? null,
        creatureTokens: data.creature_tokens ?? [],
        shownAim: null,
      }
    // Combat as broadcast (or answered over HTTP): the projection of the role;
    // a player's own values come on his personal stream only.
    case "combat_updated":
      return { ...state, combat: data.combat ?? null, me: ownValues(state.me, data.combat ?? null), shownAim: aimOfTurn(state.shownAim, data.combat) }
    // Game master stream only: what a player is about to do, during his turn.
    case "aim_shown":
      return { ...state, shownAim: aimOfTurn(data.aim, state.combat) ?? state.shownAim }
    case "aim_closed":
      return { ...state, shownAim: null }
    case "me_updated":
      return state.me ? { ...state, me: { ...state.me, ...data.me } } : state
    case "creature_tokens_updated":
      return { ...state, creatureTokens: data.creature_tokens ?? [] }
    case "creature_token_saved": {
      const others = state.creatureTokens.filter((token) => token.id !== data.creature_token.id)
      return { ...state, creatureTokens: [...others, data.creature_token].sort((a, b) => a.id - b.id) }
    }
    case "creature_token_removed":
      return { ...state, creatureTokens: state.creatureTokens.filter((token) => token.id !== data.id) }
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
        creatureTokens: data.creature_tokens ?? state.creatureTokens,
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
// state `{ map, tokens, ready, combat, me, creatureTokens, shownAim }` (`ready`: the initial state has arrived),
// `applyMove` (applies a message answered by the server over HTTP, same shape
// as the broadcast one) and `refresh` (subscribes again, so that the server
// sends a fresh initial state: pawns included).
//
// With +withCombat+, a player also listens to his personal combat stream
// (PlayerCombatChannel): his own hit points, state, actions and movement.
//
// map_published carries the map only, not the pawns: the island subscribes
// again, so that the server sends a fresh initial state through the
// projection of the role (pawns included) and the client computes no
// visibility.
export function usePartyChannel(partyId, role, createCable, withCombat = false) {
  const [state, dispatch] = useReducer(reduce, INITIAL)
  const refreshRef = useRef(() => {})

  useEffect(() => {
    const consumer = createCable ? createCable() : defaultCable()
    const identifier = { channel: "PartyChannel", party_id: partyId }
    let subscription = null
    const personal =
      withCombat && role !== "gm" ? consumer.subscriptions.create({ channel: "PlayerCombatChannel", party_id: partyId }, { received: dispatch }) : null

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
      personal?.unsubscribe()
      if (createCable) consumer.disconnect()
    }
  }, [partyId, role, createCable, withCombat])

  return { ...state, applyMove: dispatch, refresh: () => refreshRef.current() }
}

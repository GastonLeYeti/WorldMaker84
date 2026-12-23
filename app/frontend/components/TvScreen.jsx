import { useEffect, useState } from "react"
import { createConsumer } from "@rails/actioncable"
import { toEntry } from "../lib/diceRequests"
import TvExpiryBanner from "./tv/TvExpiryBanner"
import TvHeader from "./tv/TvHeader"
import TvInitiativeBand from "./tv/TvInitiativeBand"
import TvRollBand from "./tv/TvRollBand"
import TvMapStage from "./TvMapStage"

const HISTORY_SIZE = 10

// The secret of the link is what follows the last "-" of the page address.
function secretOfAddress() {
  return window.location.pathname.split("-").pop()
}

// Consumer of the screen: the secret travels in the query of the cable URL
// (never in a header nor a cookie), as the server expects.
function defaultCable() {
  return createConsumer(`/cable?tv_secret=${encodeURIComponent(secretOfAddress())}`)
}

// Creature instances seen by the players, drawn as hostile pawns.
function withCreatures(tokens, creatureTokens) {
  return [...tokens, ...creatureTokens.map((token) => ({ ...token, id: `creature-${token.id}`, kind: "hostile" }))]
}

// Content of the screen as the server last said it: nothing before the
// initial state. Pure: the same message always gives the same state.
function applyMessage(state, data) {
  switch (data?.event) {
    case "initial_state":
      return {
        party: data.party,
        map: data.map ?? null,
        tokens: data.tokens ?? [],
        creatureTokens: data.creature_tokens ?? [],
        rolls: (data.rolls ?? []).slice(-HISTORY_SIZE),
        initiative: data.initiative ?? null,
      }
    case "token_moved":
      return state && {
        ...state,
        tokens: state.tokens.map((t) => (t.id === data.token_id ? { ...t, x: data.x, y: data.y } : t)),
      }
    case "fog_updated":
    case "map_published":
    case "map_updated":
      return state && { ...state, map: data.map, tokens: data.tokens ?? [], creatureTokens: data.creature_tokens ?? state.creatureTokens ?? [] }
    case "creature_tokens_updated":
      return state && { ...state, creatureTokens: data.creature_tokens ?? [] }
    case "combat_updated":
      // The mode of the header follows the combat: an order means a combat.
      return state && { ...state, initiative: data.initiative ?? null, party: { ...state.party, mode: data.initiative ? "combat" : "exploration" } }
    case "dice_rolled":
      if (!state || state.rolls.some((roll) => roll.id === data.id)) return state
      return { ...state, rolls: [...state.rolls, data].slice(-HISTORY_SIZE) }
    default:
      return state
  }
}

// Receive-only subscription to the TvChannel of +partyId+. Returns whether the
// "ending soon" signal is on and the content of the screen. When the server closes the subscription (expiry,
// cut, new link, party closed) the page reloads its own address, so that the
// server answers the common not-found page: nothing of the party stays on
// screen. The client decides nothing.
function useTvChannel(partyId, createCable) {
  const [endingSoon, setEndingSoon] = useState(false)
  const [screen, setScreen] = useState(null)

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
          setScreen((state) => applyMessage(state, data))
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

  return { endingSoon, screen }
}

// Public page of the TV screen: strict reading, no control. The status region
// is always present so that assistive technologies announce the banner when
// it appears; the banner holds a text only (only the game master extends).
// Everything shown comes from the server messages; the latest rolls are
// listed newest first, without Defense nor verdict. When the server sends the
// turn order (`initiative`: { round, participants }) it is shown beside the
// map, names and order only.
export default function TvScreen({ partyId, labels, createCable }) {
  const { endingSoon, screen } = useTvChannel(partyId, createCable)

  return (
    <div className="tv-screen">
      <div className="tv-screen__top">
        <TvExpiryBanner kind="ending_soon" visible={endingSoon} labels={labels} />
        {screen && <TvHeader partyName={screen.party.name} mode={screen.party.mode} labels={labels.header} />}
      </div>
      {screen ? (
        <div className="tv-screen__body">
          {screen.map ? (
            <TvMapStage map={screen.map} tokens={withCreatures(screen.tokens, screen.creatureTokens ?? [])} label={labels.stage} />
          ) : (
            <p className="tv-page__waiting">{labels.waiting}</p>
          )}
          <div className={`tv-screen__side${screen.initiative && labels.initiative ? " tv-screen__side--ordered" : ""}`}>
            {screen.initiative && labels.initiative && (
              <TvInitiativeBand round={screen.initiative.round} participants={screen.initiative.participants} labels={labels.initiative} />
            )}
            <TvRollBand entries={[...screen.rolls].reverse().map(toEntry)} labels={labels.dice} />
          </div>
        </div>
      ) : (
        <p className="tv-page__waiting">{labels.waiting}</p>
      )}
    </div>
  )
}

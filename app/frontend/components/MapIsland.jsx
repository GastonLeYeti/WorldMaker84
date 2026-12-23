import { useCallback, useEffect, useId, useRef, useState } from "react"
import { fill } from "../lib/fill"
import { combatUrls, sendJson } from "../lib/combatRequests"
import { requestMove } from "../lib/moveToken"
import CombatPanel from "./combat/CombatPanel"
import CreaturePanel from "./combat/CreaturePanel"
import PlayerCombatPanel from "./combat/PlayerCombatPanel"
import TurnAnnouncer from "./combat/TurnAnnouncer"
import MapCanvas from "./MapCanvas"
import MapGeneration from "./MapGeneration"
import MapPublication from "./MapPublication"
import { MapContextPanel, MapLegendPanel, MapSelectionPanel } from "./MapHud"
import MapTokenList from "./MapTokenList"
import { usePartyChannel } from "./usePartyChannel"

const FALLBACK_WIDTH = 960
const MIN_CELL = 8
const MAX_CELL = 48
const MAX_DISPLAY_CELL = 96
const ZOOM_STEPS = [0.5, 0.75, 1, 1.5, 2]

// Side of a cell so that the grid fits the available width (and the height,
// when the table is a fixed stage: availableHeight > 0).
function cellSizeFor(map, availableWidth, availableHeight) {
  const byWidth = Math.floor(availableWidth / map.width)
  const fit = availableHeight > 0 ? Math.min(byWidth, Math.floor(availableHeight / map.height)) : byWidth
  return Math.min(MAX_CELL, Math.max(MIN_CELL, fit))
}

// Width and height of the element, kept up to date when the window is resized.
function useAvailableSize(ref) {
  const [size, setSize] = useState({ width: FALLBACK_WIDTH, height: 0 })
  useEffect(() => {
    const element = ref.current
    if (!element || typeof ResizeObserver === "undefined") return undefined
    const observer = new ResizeObserver(() => element.clientWidth > 0 && setSize({ width: element.clientWidth, height: element.clientHeight }))
    observer.observe(element)
    return () => observer.disconnect()
  }, [ref])
  return size
}

// Number of cells in each state of the fog, from the map the server sent.
function fogCounts(fog) {
  const counts = { visible: 0, seen: 0, unseen: 0 }
  fog.forEach((row) => row.forEach((state) => (counts[state] += 1)))
  return counts
}

// Text that gives the three states of the cells to assistive technologies,
// attached to the map region (nothing for the game master, who has no fog).
function FogSummary({ id, map, template }) {
  if (!map?.fog || !template) return null
  return (
    <p id={id} className="ds-visually-hidden">
      {fill(template, fogCounts(map.fog))}
    </p>
  )
}

// Creature instances drawn as hostile pawns beside the pawns of the characters
// (their own id space, hence the prefixed key).
function withCreatures(tokens, creatureTokens) {
  return [...tokens, ...creatureTokens.map((token) => ({ ...token, id: `creature-${token.id}`, creatureId: token.id, kind: "hostile" }))]
}

// Map island: draws the map and the pawns the server sends through the
// PartyChannel (same component for the game master and the players). A move
// is a PATCH over HTTP; the island never writes on the WebSocket and
// computes no rule: the server accepts or refuses, and says why. With
// combat labels the table also shows the combat (game master panel or player
// panel), the creatures on the map and announces each turn.
//   characters, creatures (game master only): sheets { id, name, token_id }
//   and bestiary entries { id, name, hit_points } of the party
export default function MapIsland({ partyId, role, labels, createCable, mapPublished, characters = [], creatures = [] }) {
  const withCombat = Boolean(labels.combat)
  const { map, tokens, ready, fogMemory, vision, combat, me, creatureTokens, applyMove, refresh } = usePartyChannel(partyId, role, createCable, withCombat)
  const [refusal, setRefusal] = useState("")
  const [pickedCell, setPickedCell] = useState(null)
  // Once a combat was seen, its end is announced.
  const [wasActive, setWasActive] = useState(false)
  if (combat && !wasActive) setWasActive(true)
  const [zoomIndex, setZoomIndex] = useState(ZOOM_STEPS.indexOf(1))
  const frame = useRef(null)
  const fogSummaryId = useId()
  const described = map?.fog && labels.fog_summary ? fogSummaryId : undefined
  const available = useAvailableSize(frame)

  // Asks for a move; resolves true when the server accepted it.
  const move = useCallback(
    async (token, x, y) => {
      setRefusal("")
      if (x < 0 || y < 0 || x >= map.width || y >= map.height) return false
      if (x === token.x && y === token.y) return false
      if (token.creatureId) {
        const answer = await sendJson("PATCH", combatUrls(partyId).creatureToken(token.creatureId), { x, y })
        if (!answer.ok) {
          setRefusal(answer.reason || labels.move_refused)
          return false
        }
        applyMove({ event: "creature_token_saved", creature_token: answer.data.creature_token })
        return true
      }
      const result = await requestMove(partyId, token.id, x, y)
      if (!result.ok) {
        setRefusal(result.reason || labels.move_refused)
        return false
      }
      applyMove(result.move)
      if (result.move?.movement) applyMove({ event: "me_updated", me: { movement: result.move.movement } })
      return true
    },
    [partyId, map, labels.move_refused, applyMove],
  )

  // End of a drag: the pawn goes back to its cell when the move is not accepted.
  const drop = useCallback(
    async (token, x, y, putBack) => {
      if (!(await move(token, x, y))) putBack()
    },
    [move],
  )

  // The game master of a table without map gets the generation screen; once
  // the map is saved, the island draws it and asks the channel for the pawns
  // the server has just placed.
  const saved = useCallback(
    (savedMap) => {
      applyMove({ event: "map_updated", map: savedMap })
      refresh()
    },
    [applyMove, refresh],
  )
  if (role === "gm" && ready && !map && labels.generation) {
    return (
      <section className="map-island" aria-label={labels.region}>
        <MapGeneration partyId={partyId} labels={labels.generation} onSaved={saved} />
      </section>
    )
  }

  const zoom = ZOOM_STEPS[zoomIndex]
  const hud = Boolean(labels.hud)
  const fitted = map ? cellSizeFor(map, available.width, hud ? available.height : 0) : 0
  const cell = Math.min(MAX_DISPLAY_CELL, Math.round(fitted * zoom))
  const placing = withCombat && role === "gm"
  const canvas = (
    <div ref={frame} className="map-island__frame">
      <MapCanvas map={map} tokens={withCombat ? withCreatures(tokens, creatureTokens) : tokens} cell={cell} role={role} onDrop={drop} onCellPress={placing ? (x, y) => setPickedCell({ x, y }) : undefined} />
      {!map && labels.empty && <p className="map-island__empty">{labels.empty}</p>}
    </div>
  )
  const alert = refusal && (
    <p role="alert" className="map-island__alert">
      {refusal}
    </p>
  )

  // The table: the map is the scene, the panels are planes of glass held above it.
  if (hud) {
    return (
      <section className="map-island map-island--hud" aria-label={labels.region} aria-describedby={described}>
        <FogSummary id={fogSummaryId} map={map} template={labels.fog_summary} />
        <div className="map-hud">
          {canvas}
          {map && <MapContextPanel
              partyId={partyId}
              role={role}
              mapPublished={mapPublished}
              labels={labels}
              combatState={withCombat ? { combat } : undefined}
              fog={{
                memory: fogMemory,
                vision,
                onMemory: (value) => applyMove({ event: "fog_memory_set", fog_memory: value }),
                onVision: (entry) => applyMove({ event: "vision_updated", vision: entry }),
              }}
            />}
          {map && (
            <div className="map-hud__side">
              {withCombat && <CombatPanels partyId={partyId} role={role} combat={combat} me={me} tokens={tokens} creatureTokens={creatureTokens} characters={characters} creatures={creatures} pickedCell={pickedCell} labels={labels} applyMove={applyMove} onError={setRefusal} />}
              <MapSelectionPanel count={tokens.length} labels={labels}>
                <MapTokenList tokens={tokens} role={role} labels={labels} onMove={move} />
              </MapSelectionPanel>
            </div>
          )}
          {map && labels.legend && (
            <MapLegendPanel
              labels={labels}
              zoom={zoom}
              canZoomIn={zoomIndex < ZOOM_STEPS.length - 1}
              canZoomOut={zoomIndex > 0}
              onZoomIn={() => setZoomIndex((index) => Math.min(index + 1, ZOOM_STEPS.length - 1))}
              onZoomOut={() => setZoomIndex((index) => Math.max(index - 1, 0))}
            />
          )}
        </div>
        {alert}
        {withCombat && <TurnAnnouncer combat={combat} me={me} wasActive={wasActive} labels={labels.combat} />}
      </section>
    )
  }

  return (
    <section className="map-island" aria-label={labels.region} aria-describedby={described}>
      <FogSummary id={fogSummaryId} map={map} template={labels.fog_summary} />
      {role === "gm" && map && labels.publication && (
        <MapPublication partyId={partyId} initiallyPublished={mapPublished} labels={labels.publication} />
      )}
      {canvas}
      {alert}
      {map && <MapTokenList tokens={tokens} role={role} labels={labels} onMove={move} />}
    </section>
  )
}

// Combat side of the table: for the game master the combat panel and the
// creatures; for a player his combat panel, during a combat only.
function CombatPanels({ partyId, role, combat, me, tokens, creatureTokens, characters, creatures, pickedCell, labels, applyMove, onError }) {
  const setCombat = (next) => applyMove({ event: "combat_updated", combat: next })
  if (role !== "gm") {
    if (!combat) return null
    return <PlayerCombatPanel partyId={partyId} combat={combat} me={me} labels={labels.combat} onMe={(values) => applyMove({ event: "me_updated", me: values })} onError={onError} />
  }
  return (
    <>
      <CombatPanel partyId={partyId} combat={combat} characters={characters} tokens={tokens} creatureTokens={creatureTokens} labels={labels.combat} onCombat={setCombat} onError={onError} />
      <CreaturePanel
        partyId={partyId}
        creatures={creatures}
        creatureTokens={creatureTokens}
        pickedCell={pickedCell}
        labels={labels.creatures}
        hpLabels={labels.combat.initiative_order}
        onSaved={(token) => applyMove({ event: "creature_token_saved", creature_token: token })}
        onRemoved={(id) => applyMove({ event: "creature_token_removed", id })}
        onError={onError}
      />
    </>
  )
}

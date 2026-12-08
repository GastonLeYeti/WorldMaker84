import { useCallback, useEffect, useRef, useState } from "react"
import { requestMove } from "../lib/moveToken"
import MapCanvas from "./MapCanvas"
import MapGeneration from "./MapGeneration"
import MapPublication from "./MapPublication"
import MapTokenList from "./MapTokenList"
import { usePartyChannel } from "./usePartyChannel"

const FALLBACK_WIDTH = 960
const MIN_CELL = 8
const MAX_CELL = 48

// Side of a cell so that the grid fits the available width.
function cellSizeFor(mapWidth, availableWidth) {
  return Math.min(MAX_CELL, Math.max(MIN_CELL, Math.floor(availableWidth / mapWidth)))
}

// Width of the element, kept up to date when the window is resized.
function useAvailableWidth(ref) {
  const [width, setWidth] = useState(FALLBACK_WIDTH)
  useEffect(() => {
    const element = ref.current
    if (!element || typeof ResizeObserver === "undefined") return undefined
    const observer = new ResizeObserver(() => element.clientWidth > 0 && setWidth(element.clientWidth))
    observer.observe(element)
    return () => observer.disconnect()
  }, [ref])
  return width
}

// Map island: draws the map and the pawns the server sends through the
// PartyChannel (same component for the game master and the players). A move
// is a PATCH over HTTP; the island never writes on the WebSocket and
// computes no rule: the server accepts or refuses, and says why.
export default function MapIsland({ partyId, role, labels, createCable, mapPublished }) {
  const { map, tokens, ready, applyMove, refresh } = usePartyChannel(partyId, role, createCable)
  const [refusal, setRefusal] = useState("")
  const frame = useRef(null)
  const availableWidth = useAvailableWidth(frame)

  // Asks for a move; resolves true when the server accepted it.
  const move = useCallback(
    async (token, x, y) => {
      setRefusal("")
      if (x < 0 || y < 0 || x >= map.width || y >= map.height) return false
      if (x === token.x && y === token.y) return false
      const result = await requestMove(partyId, token.id, x, y)
      if (!result.ok) {
        setRefusal(result.reason || labels.move_refused)
        return false
      }
      applyMove(result.move)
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

  return (
    <section className="map-island" aria-label={labels.region}>
      {role === "gm" && map && labels.publication && (
        <MapPublication partyId={partyId} initiallyPublished={mapPublished} labels={labels.publication} />
      )}
      <div ref={frame} className="map-island__frame">
        <MapCanvas map={map} tokens={tokens} cell={map ? cellSizeFor(map.width, availableWidth) : 0} role={role} onDrop={drop} />
        {!map && labels.empty && <p className="map-island__empty">{labels.empty}</p>}
      </div>
      {refusal && (
        <p role="alert" className="map-island__alert">
          {refusal}
        </p>
      )}
      {map && <MapTokenList tokens={tokens} role={role} labels={labels} onMove={move} />}
    </section>
  )
}

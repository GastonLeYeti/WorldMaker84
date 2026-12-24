import { useId } from "react"
import MapCanvas from "../../components/MapCanvas"
import Pawn from "../../components/combat/Pawn"
import { cellKey, cellsInRange, outlinePath } from "../../lib/zoneShapes"

const NAME_OFFSET = 6

// Line drawn twice, a wide edge under a coloured stroke, so that it reads on
// any ground of the map in both themes.
export function CasedPath({ d, className }) {
  return (
    <g className={className}>
      <path d={d} className="zone-cased__edge" />
      <path d={d} className="zone-cased__line" />
    </g>
  )
}

// Brackets at the four corners of a cell, with a centre dot.
export function Reticle({ side, reachable = true }) {
  const near = side * 0.06
  const far = side - near
  const arm = side * 0.24
  const corners = `M${near} ${near + arm}V${near}h${arm}M${far - arm} ${near}H${far}v${arm}M${far} ${far - arm}V${far}h${-arm}M${near + arm} ${far}H${near}v${-arm}`
  const barred = `M${near} ${near}L${far} ${far}M${far} ${near}L${near} ${far}`
  return <CasedPath d={reachable ? corners : barred} className={`zone-reticle ${reachable ? "" : "zone-reticle--out"}`.trim()} />
}

// Tile of a touched cell, set back from the grid lines.
export function TouchedCell({ x, y, side }) {
  const inset = side * 0.07
  return <rect className="zone-cell" x={x * side + inset} y={y * side + inset} width={side - 2 * inset} height={side - 2 * inset} rx={side * 0.12} />
}

// Diagonal hatching of the cells the weapon cannot reach.
export function HatchPattern({ id }) {
  return (
    <pattern id={id} width="9" height="9" patternUnits="userSpaceOnUse" patternTransform="rotate(45)">
      <rect width="9" height="9" className="zone-out__veil" />
      <path d="M0 0V9" className="zone-out__line" />
    </pattern>
  )
}

// Four-pointed burst set on a touched pawn: a mark, not only a colour.
export function HitMark({ side }) {
  const r = side * 0.2
  const waist = r * 0.36
  const points = [[0, -r], [waist, -waist], [r, 0], [waist, waist], [0, r], [-waist, waist], [-r, 0], [-waist, -waist]]
  return (
    <g className="zone-hit" transform={`translate(${side * 0.82} ${side * 0.18})`}>
      <circle r={side * 0.24} className="zone-hit__plate" />
      <polygon points={points.map((point) => point.map((value) => value.toFixed(2)).join(",")).join(" ")} className="zone-hit__burst" />
    </g>
  )
}

// One pawn on its cell, with its name when the board is large enough.
function BoardPawn({ token, side, named, below }) {
  const size = side * 1.02
  const inset = (side - size) / 2
  return (
    <g transform={`translate(${token.x * side} ${token.y * side})`} className={token.mine ? "zone-pawn zone-pawn--mine" : "zone-pawn"}>
      <g transform={`translate(${inset} ${inset})`}>
        <Pawn kind={token.kind} initial={token.name} size={size} />
      </g>
      {named && (
        <text className="zone-pawn__name" x={side / 2} y={below ? side + NAME_OFFSET : -NAME_OFFSET}>
          {token.name}
        </text>
      )}
    </g>
  )
}

// Cells of the map outside +cells+.
function cellsOutside(map, cells) {
  const inside = new Set(cells.map(cellKey))
  return map.cells.flatMap((row, y) => row.map((_, x) => ({ x, y }))).filter((cell) => !inside.has(cellKey(cell)))
}

const onMap = (map) => ({ x, y }) => x >= 0 && y >= 0 && x < map.width && y < map.height

// Pawns standing on a touched cell.
export function touchedTokens(tokens, cells) {
  const touched = new Set(cells.map(cellKey))
  return tokens.filter((token) => touched.has(cellKey(token)))
}

// A piece of the real map with an area attack on it: the ground and the grid of
// the game canvas, then the range, the touched cells, the pawns and the aimed
// cell. +zone+ is what resolveZone returns; without +showRange+ only the
// attack is drawn.
export default function ZoneBoard({ map, tokens, zone, side, origin, showRange = false, named = false }) {
  const hatch = `zone-hatch-${useId().replace(/\W/g, "")}`
  const visible = onMap(map)
  const cells = zone.cells.filter(visible)
  const range = showRange ? cellsInRange(origin, zone.reach).filter(visible) : []
  const outside = showRange ? cellsOutside(map, [...range, ...cells]) : []
  return (
    <div className="zone-board">
      <MapCanvas map={map} tokens={[]} cell={side} animated={false} />
      <svg className="zone-board__overlay" width={map.width * side} height={map.height * side} aria-hidden="true" focusable="false">
        <defs>
          <HatchPattern id={hatch} />
        </defs>
        {outside.map((cell) => (
          <rect key={cellKey(cell)} x={cell.x * side} y={cell.y * side} width={side} height={side} fill={`url(#${hatch})`} />
        ))}
        {showRange && <CasedPath d={outlinePath(range, side)} className="zone-range" />}
        {cells.map((cell) => (
          <TouchedCell key={cellKey(cell)} {...cell} side={side} />
        ))}
        <CasedPath d={outlinePath(cells, side)} className="zone-outline" />
        {tokens.map((token) => (
          <BoardPawn key={token.id} token={token} side={side} named={named} below={token.y < map.height - 1} />
        ))}
        {visible(zone.aim) && (
          <g className="zone-aim" style={{ transform: `translate(${zone.aim.x * side}px, ${zone.aim.y * side}px)` }}>
            <Reticle side={side} reachable={zone.inRange} />
          </g>
        )}
        {touchedTokens(tokens, cells).map(({ id, x, y }) => (
          <g key={id} transform={`translate(${x * side} ${y * side})`}>
            <HitMark side={side} />
          </g>
        ))}
      </svg>
    </div>
  )
}

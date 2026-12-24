import Pawn from "../Pawn"
import { cellKey, holedPath, outlinePath, touchedTokens } from "../../../lib/zoneShapes"
import { useId } from "react"

const NAME_OFFSET = 6
const place = ({ x, y }, side) => ({ transform: `translate(${x * side}px, ${y * side}px)` })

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

// Cell a fighter may move to: a light tile with a dot, so that it never reads
// as a touched one. The cells come in one after the other, from the fighter out.
export function ReachableCell({ x, y, side, steps = 0 }) {
  const inset = side * 0.07
  return (
    <g className="zone-reach" style={{ animationDelay: `${steps * 24}ms` }}>
      <rect className="zone-reach__tile" x={x * side + inset} y={y * side + inset} width={side - 2 * inset} height={side - 2 * inset} rx={side * 0.12} />
      <circle className="zone-reach__dot" cx={(x + 0.5) * side} cy={(y + 0.5) * side} r={side * 0.11} />
    </g>
  )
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

// Arrow head over a pawn the weapon may aim at.
export function TargetMark({ side }) {
  const half = side * 0.13
  const top = side * 0.02
  return <CasedPath d={`M${side / 2 - half} ${top}L${side / 2} ${top + half}L${side / 2 + half} ${top}`} className="zone-target" />
}

// One pawn on its cell, with its name when the board is large enough.
function BoardPawn({ token, side, named, below }) {
  const size = side * 1.02
  const inset = (side - size) / 2
  return (
    <g style={place(token, side)} className={token.mine ? "zone-pawn zone-pawn--mine" : "zone-pawn"}>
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

// Everything an attack draws over the ground: the range (+range+ cells, null to
// leave it out), the touched +cells+, the pawns, the +aim+ (null for none) and
// the pawns touched or possible (+targets+, cells). It decides nothing: the
// cells are given.
export function AttackMarks({ map, side, tokens, range, cells, aim, inRange = true, targets = [], named = false }) {
  const hatch = `zone-hatch-${useId().replace(/\W/g, "")}`
  const touched = touchedTokens(tokens, cells)
  const touchedIds = new Set(touched.map(({ id }) => id))
  const possible = new Set(targets.map(cellKey))
  return (
    <>
      {range && (
        <>
          <defs>
            <HatchPattern id={hatch} />
          </defs>
          <path d={holedPath(map, [...range, ...cells], side)} fillRule="evenodd" fill={`url(#${hatch})`} />
          <CasedPath d={outlinePath(range, side)} className="zone-range" />
        </>
      )}
      {cells.map((cell) => (
        <TouchedCell key={cellKey(cell)} {...cell} side={side} />
      ))}
      <CasedPath d={outlinePath(cells, side)} className="zone-outline" />
      {tokens.map((token) => (
        <BoardPawn key={token.id} token={token} side={side} named={named} below={token.y < map.height - 1} />
      ))}
      {aim && (
        <g className="zone-aim" style={place(aim, side)}>
          <Reticle side={side} reachable={inRange} />
        </g>
      )}
      {tokens.filter((token) => possible.has(cellKey(token)) && !touchedIds.has(token.id)).map((token) => (
        <g key={token.id} style={place(token, side)}>
          <TargetMark side={side} />
        </g>
      ))}
      {touched.map((token) => (
        <g key={token.id} style={place(token, side)}>
          <HitMark side={side} />
        </g>
      ))}
    </>
  )
}

import { useState } from "react"
import { fill } from "../../lib/fill"
import { plural } from "../../lib/plural"
import { cellAt, cellKey, clampCell, gridDistance, touchedTokens } from "../../lib/zoneShapes"
import { ARROWS } from "./zones/useAim"
import { AttackMarks, ReachableCell, Reticle } from "./zones/ZoneMarks"

// The map during a combat: the canvas (+children+) under the marks of the
// tactics. While a weapon is aimed the board takes the pointer and the keys;
// during a move the player may also choose his cell with the keys. The cells
// are those of the server.
//   view: { kind: "aim", ... } | { kind: "shown", aim } | { kind: "moves" } | null
export default function CombatBoard({ map, side, tactics, view, onMove, labels, children }) {
  const [cursor, setCursor] = useState(null)
  const [announcement, setAnnouncement] = useState("")
  const aiming = view?.kind === "aim"
  const choosing = view?.kind === "moves" && Boolean(onMove)
  const { aim, fighter, reach } = tactics
  const reachable = new Set(reach.map(cellKey))

  const handleKey = (event) => {
    if (aiming && ARROWS[event.key]) aim.pressKey(event.key)
    else if (aiming && (event.key === "Enter" || event.key === " ")) aim.toggleFixed()
    else if (choosing && ARROWS[event.key]) moveCursor(event.key)
    else if (choosing && (event.key === "Enter" || event.key === " ")) confirmMove()
    else return
    event.preventDefault()
  }
  const moveCursor = (key) => {
    const from = cursor ?? fighter.token
    const cell = clampCell({ x: from.x + ARROWS[key][0], y: from.y + ARROWS[key][1] }, map)
    setCursor(cell)
    const verdict = reachable.has(cellKey(cell)) ? labels.reachable : labels.unreachable
    setAnnouncement(`${fill(labels.cell, { column: cell.x + 1, row: cell.y + 1 })}. ${verdict}`)
  }
  const confirmMove = () => {
    if (!cursor) return
    onMove(cursor)
    setCursor(null)
  }

  const handlers = {
    onKeyDown: handleKey,
    onBlur: () => setCursor(null),
    ...(aiming && {
      onPointerMove: (event) => event.pointerType === "mouse" && !aim.fixed && aim.pointAt(cellAt(event, side, map)),
      onClick: (event) => aim.press(cellAt(event, side, map)),
    }),
  }
  const interactive = aiming || choosing
  const className = ["combat-board", aiming && "combat-board--aiming", aiming && aim.fixed && "combat-board--fixed"].filter(Boolean).join(" ")
  const a11y = interactive ? { role: "application", tabIndex: 0, "aria-label": aiming ? labels.board : labels.move_board, "aria-describedby": "combat-board-help" } : {}

  return (
    <div className={className} {...a11y} {...(interactive ? handlers : {})}>
      {children}
      <svg className="zone-board__overlay" width={map.width * side} height={map.height * side} aria-hidden="true" focusable="false">
        <Marks map={map} side={side} tactics={tactics} view={view} />
        {choosing && cursor && (
          <g className="zone-aim" style={{ transform: `translate(${cursor.x * side}px, ${cursor.y * side}px)` }}>
            <Reticle side={side} reachable={reachable.has(cellKey(cursor))} />
          </g>
        )}
      </svg>
      {interactive && <p id="combat-board-help" className="ds-visually-hidden">{helpText(aiming, tactics.directional, labels)}</p>}
      <p className="ds-visually-hidden" role="status">{aiming ? aimSentence(tactics, labels) : announcement}</p>
    </div>
  )
}

function Marks({ map, side, tactics, view }) {
  if (view?.kind === "moves") {
    const origin = tactics.fighter.token
    return tactics.reach.map((cell) => <ReachableCell key={cellKey(cell)} {...cell} side={side} steps={gridDistance(origin, cell)} />)
  }
  if (view?.kind === "shown") return <AttackMarks map={map} side={side} tokens={tactics.pawns} range={null} cells={view.cells} aim={view.aim} named />
  if (view?.kind !== "aim") return null
  const { range, cells, aim, directional, inRange, targets, pawns } = tactics
  return <AttackMarks map={map} side={side} tokens={pawns} range={range} cells={cells} aim={directional ? null : aim.aim} inRange={inRange} targets={targets} named />
}

const helpText = (aiming, directional, labels) => (aiming ? (directional ? labels.help_direction : labels.help_cell) : labels.help_move)

// What is read aloud, once the aim is fixed only: a moving pointer would flood it.
function aimSentence({ aim, directional, inRange, refusal, cells, pawns, ready }, labels) {
  if (!aim.fixed || !ready) return ""
  const touched = touchedTokens(pawns, cells)
  return [
    directional ? labels.directions[aim.direction] : fill(labels.cell, { column: aim.aim.x + 1, row: aim.aim.y + 1 }),
    !inRange && labels[refusal],
    inRange && plural(labels.touched_count, cells.length),
    touched.length > 0 ? fill(labels.touched_names, { names: touched.map(({ name }) => name).join(", ") }) : labels.nobody,
  ].filter(Boolean).join(". ")
}

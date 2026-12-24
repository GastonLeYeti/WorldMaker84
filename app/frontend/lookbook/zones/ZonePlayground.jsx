import { useEffect, useRef, useState } from "react"
import Pawn from "../../components/combat/Pawn"
import Segmented from "../../components/Segmented"
import { fill } from "../../lib/fill"
import { plural } from "../../lib/plural"
import { directionTowards, DIRECTIONS, gridDistance, resolveZone, rotate, SHAPES } from "../../lib/zoneShapes"
import ZoneBoard, { touchedTokens } from "./ZoneBoard"
import ZoneGlyph from "./ZoneGlyph"
import ZoneLegend from "./ZoneLegend"

const MIN_CELL = 30
const MAX_CELL = 60
// Height kept for the title, the shapes and the legend around the board.
const RESERVED_HEIGHT = 250
const ARROWS = { ArrowUp: [0, -1], ArrowDown: [0, 1], ArrowLeft: [-1, 0], ArrowRight: [1, 0] }
const TURNS = { ArrowUp: -1, ArrowLeft: -1, ArrowDown: 1, ArrowRight: 1 }
// Places of the compass, row by row; the attacker stands in the middle.
const COMPASS = ["nw", "n", "ne", "w", null, "e", "sw", "s", "se"]

const clamp = (value, low, high) => Math.min(high, Math.max(low, value))

// Side of a cell so that the whole map fits the width of its container and the
// height of the window.
function useCellSide(map) {
  const ref = useRef(null)
  const [side, setSide] = useState(MIN_CELL)
  useEffect(() => {
    const measure = () => {
      const byWidth = ref.current.clientWidth / map.width
      const byHeight = (window.innerHeight - RESERVED_HEIGHT) / map.height
      setSide(clamp(Math.floor(Math.min(byWidth, byHeight)), MIN_CELL, MAX_CELL))
    }
    measure()
    window.addEventListener("resize", measure)
    return () => window.removeEventListener("resize", measure)
  }, [map.width, map.height])
  return [ref, side]
}

// Shape, size, direction and aimed cell. The aim follows the pointer until it
// is fixed by a click, a tap or a key.
function useAttack({ origin, map, initial }) {
  const [shape, setShape] = useState(initial.shape)
  const [sizes, setSizes] = useState(() => Object.fromEntries(Object.entries(SHAPES).map(([name, { sizes: all }]) => [name, all[Math.min(1, all.length - 1)]])))
  const [aim, setAim] = useState(initial.aim)
  const [direction, setDirection] = useState(initial.direction)
  const [fixed, setFixed] = useState(false)
  const directional = SHAPES[shape].anchor === "origin"

  const pointAt = (cell) => (directional ? setDirection(directionTowards(origin, cell) ?? direction) : setAim(cell))
  // The same place pressed twice frees the aim; anywhere else moves it.
  const press = (cell) => {
    const same = directional ? directionTowards(origin, cell) === direction : gridDistance(aim, cell) === 0
    setFixed(!(fixed && same))
    pointAt(cell)
  }
  const pressKey = (key) => {
    if (directional) setDirection(rotate(direction, TURNS[key]))
    else setAim({ x: clamp(aim.x + ARROWS[key][0], 0, map.width - 1), y: clamp(aim.y + ARROWS[key][1], 0, map.height - 1) })
    setFixed(true)
  }
  const face = (name) => {
    setDirection(name)
    setFixed(true)
  }
  return {
    shape, setShape, size: sizes[shape], setSize: (size) => setSizes({ ...sizes, [shape]: size }),
    aim, direction, directional, fixed, toggleFixed: () => setFixed(!fixed), pointAt, press, pressKey, face,
  }
}

function ShapePicker({ shape, onChange, labels }) {
  return (
    <div className="zone-picker ds-plane ds-e1" role="group" aria-label={labels.shape}>
      {Object.entries(SHAPES).map(([name, { sizes }]) => (
        <button key={name} type="button" className="zone-picker__shape" aria-pressed={name === shape ? "true" : "false"} onClick={() => onChange(name)}>
          <ZoneGlyph shape={name} size={sizes[0]} box={24} />
          {labels.shapes[name].name}
        </button>
      ))}
    </div>
  )
}

function SizeField({ shape, size, onChange, labels }) {
  const { sizes } = SHAPES[shape]
  return (
    <div className="zone-panel__field">
      <span id="zone-size-label" className="ds-field__label">{labels.shapes[shape].unit}</span>
      {sizes.length > 1
        ? <Segmented key={shape} labelledBy="zone-size-label" options={sizes.map((value) => [value, String(value)])} value={size} onChange={onChange} />
        : <p className="zone-panel__fixed">{labels.single_size}</p>}
    </div>
  )
}

// Eight directions around the attacker; a shape laid on a cell has none.
function Compass({ directional, direction, onFace, attacker, labels }) {
  return (
    <div className="zone-panel__field">
      <span id="zone-direction-label" className="ds-field__label">{labels.direction}</span>
      {directional ? (
        <div className="zone-compass" role="group" aria-labelledby="zone-direction-label">
          {COMPASS.map((name) => name
            ? (
              <button key={name} type="button" className="zone-compass__point" aria-label={labels.directions[name]} aria-pressed={name === direction ? "true" : "false"} onClick={() => onFace(name)}>
                <svg className="ds-icon" viewBox="-12 -12 24 24" aria-hidden="true" focusable="false">
                  <path d="M0 8V-8M-6 -2L0 -8L6 -2" transform={`rotate(${DIRECTIONS.findIndex((entry) => entry.name === name) * 45})`} />
                </svg>
              </button>
            )
            : <span key="attacker" className="zone-compass__centre"><Pawn kind={attacker.kind} initial={attacker.name} size={40} /></span>)}
        </div>
      ) : <p className="zone-panel__fixed">{labels.no_direction}</p>}
    </div>
  )
}

// Word that tells a touched pawn apart: the attacker, an ally or a foe.
function relation(token) {
  if (token.mine) return "self"
  return token.kind === "hostile" ? "foe" : "ally"
}

function TouchedList({ tokens, labels }) {
  if (tokens.length === 0) return <p className="zone-panel__fixed">{labels.nobody}</p>
  return (
    <ul className="zone-touched">
      {tokens.map((token) => (
        <li key={token.id}>
          <Pawn kind={token.kind} initial={token.name} size={32} />
          <span className="zone-touched__name">{token.name}</span>
          <span className={`ds-chip ${relation(token) === "foe" ? "" : "ds-chip--warning"}`.trim()}>{labels.relations[relation(token)]}</span>
        </li>
      ))}
    </ul>
  )
}

// What the attack would do, in words: distance, cells and pawns.
function Outcome({ zone, distance, cells, touched, directional, labels }) {
  const verdict = zone.inRange ? labels.in_range : labels.out_of_range
  return (
    <section className="zone-panel__outcome" aria-labelledby="zone-outcome-title">
      <h2 id="zone-outcome-title">{labels.outcome}</h2>
      <div className="zone-panel__facts">
        {!directional && <span className="ds-chip">{plural(labels.distance, distance)}</span>}
        <span className={`ds-chip ds-chip--${zone.inRange ? "success" : "danger"}`}>{directional ? plural(labels.own_range, zone.reach) : verdict}</span>
        {zone.inRange && <span className="ds-chip">{plural(labels.touched_cells, cells.length)}</span>}
      </div>
      <h3>{fill(labels.touched_pawns, { count: touched.length })}</h3>
      <TouchedList tokens={touched} labels={labels} />
    </section>
  )
}

// Cell of the board under a pointer event.
function cellAt(event, side, map) {
  const box = event.currentTarget.getBoundingClientRect()
  return {
    x: clamp(Math.floor((event.clientX - box.left) / side), 0, map.width - 1),
    y: clamp(Math.floor((event.clientY - box.top) / side), 0, map.height - 1),
  }
}

// Try an area attack on a piece of map: shape, size, direction, and an aim
// moved by the pointer, by a tap or by the arrow keys.
export default function ZonePlayground({ map, tokens, range, initial, labels }) {
  const attacker = tokens.find(({ mine }) => mine)
  const attack = useAttack({ origin: attacker, map, initial })
  const [boardRef, side] = useCellSide(map)
  const [announcement, setAnnouncement] = useState("")
  const announce = useRef(false)

  const zone = resolveZone({ ...attack, origin: attacker, range })
  const cells = zone.cells.filter(({ x, y }) => x >= 0 && y >= 0 && x < map.width && y < map.height)
  const touched = touchedTokens(tokens, cells)
  const distance = gridDistance(attacker, zone.aim)
  const sentence = [
    fill(labels.aimed_cell, { column: zone.aim.x + 1, row: zone.aim.y + 1 }),
    zone.inRange ? labels.in_range : labels.out_of_range,
    zone.inRange && plural(labels.touched_cells, cells.length),
    touched.length > 0 ? fill(labels.touched_names, { names: touched.map(({ name }) => name).join(", ") }) : labels.nobody,
  ].filter(Boolean).join(". ")

  // Read aloud after a key or a press only: a moving pointer would flood it.
  useEffect(() => {
    if (!announce.current) return
    announce.current = false
    setAnnouncement(sentence)
  }, [sentence])

  const handleKey = (event) => {
    if (ARROWS[event.key]) {
      announce.current = true
      attack.pressKey(event.key)
    } else if (event.key === "Enter" || event.key === " ") attack.toggleFixed()
    else return
    event.preventDefault()
  }
  const handlePress = (event) => {
    announce.current = true
    attack.press(cellAt(event, side, map))
  }

  return (
    <main className="zone-lab zone-lab--wide">
      <header className="zone-lab__header zone-lab__header--row">
        <h1>{labels.title}</h1>
        <p id="zone-help">{attack.directional ? labels.help_direction : labels.help_cell}</p>
      </header>
      <ShapePicker shape={attack.shape} onChange={attack.setShape} labels={labels} />
      <div className="zone-play">
        <div className="zone-play__stage" ref={boardRef}>
          <div
            className={`zone-play__board ${attack.fixed ? "zone-play__board--fixed" : ""}`.trim()}
            role="application"
            tabIndex={0}
            aria-label={labels.board}
            aria-describedby="zone-help"
            onPointerMove={(event) => event.pointerType === "mouse" && !attack.fixed && attack.pointAt(cellAt(event, side, map))}
            onClick={handlePress}
            onKeyDown={handleKey}
          >
            <ZoneBoard map={map} tokens={tokens} zone={zone} side={side} origin={attacker} showRange named />
          </div>
          <ZoneLegend labels={labels.legend} />
        </div>
        <div className="zone-panel ds-card">
          <SizeField shape={attack.shape} size={attack.size} onChange={attack.setSize} labels={labels} />
          <Compass directional={attack.directional} direction={attack.direction} onFace={attack.face} attacker={attacker} labels={labels} />
          <p className="zone-panel__aim"><span className={`zone-panel__pin ${attack.fixed ? "zone-panel__pin--fixed" : ""}`.trim()} aria-hidden="true" />{attack.fixed ? labels.aim_fixed : labels.aim_free}</p>
          <Outcome zone={zone} distance={distance} cells={cells} touched={touched} directional={attack.directional} labels={labels} />
        </div>
      </div>
      <p className="ds-visually-hidden" role="status">{announcement}</p>
    </main>
  )
}

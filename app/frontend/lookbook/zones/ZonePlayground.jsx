import { useEffect, useRef, useState } from "react"
import Segmented from "../../components/Segmented"
import Compass from "../../components/combat/zones/Compass"
import TouchedList from "../../components/combat/zones/TouchedList"
import ZoneBoard from "../../components/combat/zones/ZoneBoard"
import ZoneGlyph from "../../components/combat/zones/ZoneGlyph"
import ZoneLegend from "../../components/combat/zones/ZoneLegend"
import { ARROWS, useAim } from "../../components/combat/zones/useAim"
import { fill } from "../../lib/fill"
import { plural } from "../../lib/plural"
import { cellAt, cellKey, directionNamed, gridDistance, onMap, resolveZone, SHAPES, touchedTokens } from "../../lib/zoneShapes"

const MIN_CELL = 30
const MAX_CELL = 60
// Height kept for the title, the shapes and the legend around the board.
const RESERVED_HEIGHT = 250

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

// Shape and size with the aim.
function useAttack({ origin, map, initial }) {
  const [shape, setShape] = useState(initial.shape)
  const [sizes, setSizes] = useState(() => Object.fromEntries(Object.entries(SHAPES).map(([name, { sizes: all }]) => [name, all[Math.min(1, all.length - 1)]])))
  const directional = SHAPES[shape].anchor === "origin"
  const aim = useAim({ origin, map, directional, initial })
  return { ...aim, shape, setShape, size: sizes[shape], setSize: (size) => setSizes({ ...sizes, [shape]: size }), directional }
}

// Cells touched by the attack, among the +effects+ the server computed with the
// rule of the game: "<shape>-<size>" then the direction or the aimed cell, each
// a list of cell numbers (row by row).
function touchedBy(effects, map, { shape, size, directional }) {
  return (aim, direction) => (effects[`${shape}-${size}`]?.[directional ? direction : cellKey(aim)] ?? []).map((index) => ({ x: index % map.width, y: Math.floor(index / map.width) }))
}

// Number of cells a wall protects: those of the full shape that the attack does
// not touch, the walls themselves left out.
function shieldedCount(map, zone, { shape, size, directional, direction }, origin) {
  if (!zone.inRange) return 0
  const centre = directional ? origin : zone.aim
  const whole = SHAPES[shape].offsets(size, directionNamed(direction)).map(({ dx, dy }) => ({ x: centre.x + dx, y: centre.y + dy }))
  return whole.filter(onMap(map)).filter(({ x, y }) => map.cells[y][x] !== "wall").length - zone.cells.length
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
function DirectionField({ directional, direction, onFace, attacker, labels }) {
  return (
    <div className="zone-panel__field">
      {directional ? <Compass direction={direction} onFace={onFace} attacker={attacker} labels={labels} /> : (
        <>
          <span className="ds-field__label">{labels.direction}</span>
          <p className="zone-panel__fixed">{labels.no_direction}</p>
        </>
      )}
    </div>
  )
}

// What the attack would do, in words: distance, cells and pawns.
function Outcome({ zone, distance, shielded, touched, attacker, directional, labels }) {
  const verdict = zone.inRange ? labels.in_range : labels.out_of_range
  return (
    <section className="zone-panel__outcome" aria-labelledby="zone-outcome-title">
      <h2 id="zone-outcome-title">{labels.outcome}</h2>
      <div className="zone-panel__facts">
        {!directional && <span className="ds-chip">{plural(labels.distance, distance)}</span>}
        <span className={`ds-chip ds-chip--${zone.inRange ? "success" : "danger"}`}>{directional ? plural(labels.own_range, zone.reach) : verdict}</span>
        {zone.inRange && <span className="ds-chip">{plural(labels.touched_cells, zone.cells.length)}</span>}
        {shielded > 0 && <span className="ds-chip ds-chip--warning">{plural(labels.shielded, shielded)}</span>}
      </div>
      <h3>{fill(labels.touched_pawns, { count: touched.length })}</h3>
      <TouchedList tokens={touched} attacker={attacker} labels={labels} />
    </section>
  )
}

// Try an area attack on a piece of map: shape, size, direction, and an aim
// moved by the pointer, by a tap or by the arrow keys.
export default function ZonePlayground({ map, tokens, range, initial, effects, labels }) {
  const attacker = tokens.find(({ mine }) => mine)
  const attack = useAttack({ origin: attacker, map, initial })
  const [boardRef, side] = useCellSide(map)
  const [announcement, setAnnouncement] = useState("")
  const announce = useRef(false)

  const zone = resolveZone({ ...attack, origin: attacker, range, touched: touchedBy(effects, map, attack) })
  const touched = touchedTokens(tokens, zone.cells)
  const shielded = shieldedCount(map, zone, attack, attacker)
  const distance = gridDistance(attacker, zone.aim)
  const sentence = [
    fill(labels.aimed_cell, { column: zone.aim.x + 1, row: zone.aim.y + 1 }),
    zone.inRange ? labels.in_range : labels.out_of_range,
    zone.inRange && plural(labels.touched_cells, zone.cells.length),
    shielded > 0 && plural(labels.shielded, shielded),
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
        <p>{labels.wall_hint}</p>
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
          <DirectionField directional={attack.directional} direction={attack.direction} onFace={attack.face} attacker={attacker} labels={labels} />
          <p className="zone-panel__aim"><span className={`zone-panel__pin ${attack.fixed ? "zone-panel__pin--fixed" : ""}`.trim()} aria-hidden="true" />{attack.fixed ? labels.aim_fixed : labels.aim_free}</p>
          <Outcome zone={zone} distance={distance} shielded={shielded} touched={touched} attacker={attacker} directional={attack.directional} labels={labels} />
        </div>
      </div>
      <p className="ds-visually-hidden" role="status">{announcement}</p>
    </main>
  )
}

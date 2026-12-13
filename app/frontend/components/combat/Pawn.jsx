import shapes from "../../lib/pawn_shapes.json"

const HALF = 24
const RADIUS = 20

// Pawn drawn as SVG, the React twin of PawnComponent: same outlines
// (pawn_shapes.json), same classes (ds-pawn). A shape and an initial, never the
// colour alone. Decorative unless a +label+ is given.
export default function Pawn({ kind = "player", initial, state = "present", label, size = 48 }) {
  const shape = shapes[kind]
  if (!shape) throw new Error(`unknown pawn kind ${JSON.stringify(kind)}`)
  const points = shape.type === "polygon" ? shape.points.map(([x, y]) => `${(x * RADIUS).toFixed(2)},${(y * RADIUS).toFixed(2)}`).join(" ") : null
  const a11y = label ? { role: "img", "aria-label": label } : { "aria-hidden": "true", focusable: "false" }
  const className = ["ds-pawn", `ds-pawn--${kind}`, state !== "present" && `ds-pawn--${state}`].filter(Boolean).join(" ")
  return (
    <svg className={className} viewBox={`${-HALF} ${-HALF} ${HALF * 2} ${HALF * 2}`} width={size} height={size} {...a11y}>
      {points ? <polygon points={points} className="ds-pawn__body" /> : <circle cx="0" cy="0" r={RADIUS} className="ds-pawn__body" />}
      {initial && (
        <text x="0" y="0" className="ds-pawn__initial">
          {initial.slice(0, 1).toUpperCase()}
        </text>
      )}
    </svg>
  )
}

import { cellKey, directionNamed, SHAPES } from "../../../lib/zoneShapes"

// Extent of a list of offsets on one axis, the anchor cell included.
function extent(values) {
  return [Math.min(0, ...values), Math.max(0, ...values)]
}

// A shape reduced to its cells, drawn from the same geometry as the board. The
// ring marks the aimed cell, the disc the attacker. +side+ in pixels per cell;
// +box+ (optional) fits the glyph in a fixed square instead.
export default function ZoneGlyph({ shape, size, direction = "e", side = 8, box }) {
  const { anchor, offsets } = SHAPES[shape]
  const cells = offsets(size, directionNamed(direction))
  const [left, right] = extent(cells.map(({ dx }) => dx))
  const [top, bottom] = extent(cells.map(({ dy }) => dy))
  const width = right - left + 1
  const height = bottom - top + 1
  const dimensions = box ? { width: box, height: box } : { width: width * side, height: height * side }
  return (
    <svg className="zone-glyph" viewBox={`${left} ${top} ${width} ${height}`} {...dimensions} aria-hidden="true" focusable="false">
      {cells.map(({ dx, dy }) => (
        <rect key={cellKey({ x: dx, y: dy })} x={dx + 0.07} y={dy + 0.07} width="0.86" height="0.86" rx="0.16" className="zone-glyph__cell" />
      ))}
      {anchor === "origin" ? <circle cx="0.5" cy="0.5" r="0.4" className="zone-glyph__origin" /> : <circle cx="0.5" cy="0.5" r="0.22" className="zone-glyph__aim" />}
    </svg>
  )
}

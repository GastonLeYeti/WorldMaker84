import { useEffect, useLayoutEffect, useRef } from "react"
import { Circle, Group, Layer, Line, Rect, Shape, Stage, Text } from "react-konva"
import Konva from "konva"
import { cssToken, prefersReducedMotion } from "../lib/cssToken"
import { drawFogCloud } from "../lib/fogCloud"
import { pawnOutline } from "../lib/pawnShapes"

const TWEEN_SECONDS = 0.2

// Fill (token) of each kind of cell drawn as a node; "empty" is only the grid.
// Materials of the map: the ground reads as grass, stone, water and roofs.
const CELL_FILLS = {
  terrain: { token: "--m-under" },
  wall: { token: "--m-stone-lo" },
  city: { token: "--m-wood" },
  building: { token: "--m-road" },
}

// Colours and font of the canvas, all read from the design system tokens.
function readPalette() {
  return {
    hairline: cssToken("--l-grid"),
    surface: cssToken("--m-grass"),
    page: cssToken("--c-plane"),
    ink: cssToken("--c-ink"),
    shadow: cssToken("--p-shadow"),
    accent: cssToken("--c-accent"),
    success: cssToken("--c-success"),
    fontUi: cssToken("--f") || "sans-serif",
    fontSize: parseInt(cssToken("--t1"), 10) || 13,
    fogSeen: cssToken("--c-fog-seen"),
    fogUnseen: cssToken("--c-fog-unseen"),
    fogCloudLit: cssToken("--c-fog-cloud-lit"),
    fogCloudShade: cssToken("--c-fog-cloud-shade"),
    cells: Object.fromEntries(Object.entries(CELL_FILLS).map(([kind, { token }]) => [kind, cssToken(token)])),
  }
}

// One shape drawing every line of the grid (a single node named "grid").
function GridLines({ width, height, cell, stroke }) {
  const sceneFunc = (context, shape) => {
    context.beginPath()
    for (let x = 0; x <= width; x += 1) {
      context.moveTo(x * cell, 0)
      context.lineTo(x * cell, height * cell)
    }
    for (let y = 0; y <= height; y += 1) {
      context.moveTo(0, y * cell)
      context.lineTo(width * cell, y * cell)
    }
    context.strokeShape(shape)
  }
  return <Shape name="grid" sceneFunc={sceneFunc} stroke={stroke} strokeWidth={1} listening={false} />
}

// Walls, cities, buildings and terrain: one node per cell of that kind.
function CellNodes({ map, cell, palette }) {
  const nodes = []
  map.cells.forEach((row, y) => {
    row.forEach((kind, x) => {
      if (!CELL_FILLS[kind]) return
      nodes.push(
        <Rect
          key={`${x}-${y}`}
          name={`cell-${kind}`}
          x={x * cell}
          y={y * cell}
          width={cell}
          height={cell}
          fill={palette.cells[kind]}
          listening={false}
        />,
      )
    })
  })
  return nodes
}

// Fog of war of a player map: one node per cell that is not currently visible,
// a flat cloud when never seen ("fog-unseen", opaque), a translucent veil when
// seen ("fog-seen"). The soft edges and the puffs of the cloud are drawn by one
// shape, and the whole fog is cached as an image so that a pawn moving does not
// redraw it. The states come from the server (map.fog); nothing is computed here.
function FogNodes({ map, cell, palette }) {
  const groupRef = useRef(null)
  const cloud = { cloud: palette.fogUnseen, cloudLit: palette.fogCloudLit, cloudShade: palette.fogCloudShade }
  const nodes = []
  map.fog.forEach((row, y) => {
    row.forEach((state, x) => {
      if (state === "visible") return
      const unseen = state === "unseen"
      nodes.push(
        <Rect
          key={`fog-${x}-${y}`}
          name={unseen ? "fog-unseen" : "fog-seen"}
          x={x * cell}
          y={y * cell}
          width={cell}
          height={cell}
          fill={unseen ? palette.fogUnseen : palette.fogSeen}
          listening={false}
        />,
      )
    })
  })
  const cloudScene = (context) => drawFogCloud(context._context, map.fog, cell, cloud)
  useLayoutEffect(() => {
    groupRef.current?.cache({ x: 0, y: 0, width: map.width * cell, height: map.height * cell })
  }, [map.fog, map.width, map.height, cell, palette.fogSeen, palette.fogUnseen, palette.fogCloudLit, palette.fogCloudShade])
  return (
    <Group ref={groupRef} name="fog" listening={false}>
      {nodes}
      <Shape name="fog-cloud" sceneFunc={cloudScene} listening={false} />
    </Group>
  )
}

// Body of a pawn: the outline of its kind (disc by default), from the shared
// shape file also used by the Rails views.
function PawnBody({ kind, radius, palette, mine }) {
  const outline = pawnOutline(kind, radius)
  const style = {
    fill: palette.ink,
    stroke: mine ? palette.accent : palette.page,
    strokeWidth: mine ? 3 : 2,
    shadowColor: palette.shadow,
    shadowBlur: 4,
    shadowOffsetY: 3,
    shadowOpacity: 0.5,
  }
  if (outline.type === "circle") return <Circle radius={radius} {...style} />
  return <Line points={outline.points} closed {...style} />
}

// A pawn: the Konva group is placed on its cell. The position is not a React
// prop: it is set at mount and then moved by a tween (or a jump under
// prefers-reduced-motion), so that React never fights the animation.
function Pawn({ token, cell, palette, mine, movable, rows, onDrop, animated }) {
  const groupRef = useRef(null)
  const placed = useRef(false)
  const target = { x: token.x * cell + cell / 2, y: token.y * cell + cell / 2 }

  useEffect(() => {
    const node = groupRef.current
    const arrived = Math.abs(node.x() - target.x) < 0.5 && Math.abs(node.y() - target.y) < 0.5
    if (!placed.current || arrived || !animated || prefersReducedMotion()) {
      node.position(target)
    } else {
      node.to({ ...target, duration: TWEEN_SECONDS, easing: Konva.Easings.EaseInOut })
    }
    placed.current = true
  }, [target.x, target.y]) // eslint-disable-line react-hooks/exhaustive-deps

  const handleDragEnd = (event) => {
    if (!movable) return
    const node = event.target
    const column = Math.floor(node.x() / cell)
    const row = Math.floor(node.y() / cell)
    onDrop(token, column, row, () => node.position(target))
  }

  const radius = Math.max(cell * 0.34, 4)
  const labelBelow = token.y < rows - 1
  const fontSize = palette.fontSize
  return (
    <Group ref={groupRef} name="token" tokenId={token.id} draggable={movable} onDragEnd={handleDragEnd}>
      <PawnBody kind={token.kind} radius={radius} palette={palette} mine={mine} />
      <Text
        text={String(token.label ?? "").slice(0, 1).toUpperCase()}
        fontFamily={palette.fontUi}
        fontStyle="bold"
        fontSize={Math.max(radius, 8)}
        fill={palette.page}
        width={radius * 2}
        height={radius * 2}
        x={-radius}
        y={-radius}
        align="center"
        verticalAlign="middle"
        listening={false}
      />
      <Text
        text={token.label}
        fontFamily={palette.fontUi}
        fontSize={fontSize}
        fill={palette.ink}
        stroke={palette.page}
        strokeWidth={3}
        fillAfterStrokeEnabled
        width={cell * 4}
        align="center"
        x={-cell * 2}
        y={labelBelow ? radius + 2 : -radius - fontSize - 2}
        listening={false}
      />
    </Group>
  )
}

// Click and tap handlers of the stage that report the pressed cell; none
// without +onCellPress+.
function pressHandlers(cell, onCellPress) {
  if (!onCellPress) return {}
  const press = (event) => {
    const point = event.target.getStage().getPointerPosition()
    if (point) onCellPress(Math.floor(point.x / cell), Math.floor(point.y / cell))
  }
  return { onClick: press, onTap: press }
}

// Canvas of the map: grid, cells, start points and pawns. Everything it draws
// comes from the server projection; it computes no visibility.
// +onCellPress+ (the editor only): called with the column and the row of a
// pressed cell; the game screens do not pass it.
export default function MapCanvas({ map, tokens, cell, role, onDrop, labelSize, animated = true, onCellPress }) {
  const palette = readPalette()
  if (labelSize) palette.fontSize = labelSize
  // No map served (player before publication): an empty one-pixel stage, nothing is drawn.
  if (!map) {
    return (
      <Stage width={1} height={1}>
        <Layer />
      </Stage>
    )
  }
  const width = map.width * cell
  const height = map.height * cell
  return (
    <Stage width={width} height={height} {...pressHandlers(cell, onCellPress)}>
      <Layer>
        <Rect width={width} height={height} fill={palette.surface} listening={false} />
        <CellNodes map={map} cell={cell} palette={palette} />
        <GridLines width={map.width} height={map.height} cell={cell} stroke={palette.hairline} />
        {map.fog && <FogNodes map={map} cell={cell} palette={palette} />}
        {(map.start_points ?? []).map(([x, y]) => (
          <Circle
            key={`start-${x}-${y}`}
            name="start-point"
            x={x * cell + cell / 2}
            y={y * cell + cell / 2}
            radius={Math.max(cell * 0.4, 4)}
            stroke={palette.success}
            strokeWidth={2}
            dash={[4, 3]}
            listening={false}
          />
        ))}
        {tokens.map((token) => (
          <Pawn
            key={token.id}
            token={token}
            cell={cell}
            palette={palette}
            mine={token.mine === true}
            movable={role === "gm" || token.mine === true}
            rows={map.height}
            onDrop={onDrop}
            animated={animated}
          />
        ))}
      </Layer>
    </Stage>
  )
}

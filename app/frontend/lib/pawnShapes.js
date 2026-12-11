import shapes from "./pawn_shapes.json"

// Outline of a pawn by kind (player: disc, npc: diamond, hostile: hexagon).
// The same file draws the pawns of the Rails views (PawnComponent): one source.
// Returns { type: "circle" } or { type: "polygon", points: [x1, y1, ...] }
// scaled to +radius+ (a flat list, the form Konva expects).
export function pawnOutline(kind, radius) {
  const shape = shapes[kind] ?? shapes.player
  if (shape.type === "circle") return { type: "circle" }
  return { type: "polygon", points: shape.points.flatMap(([x, y]) => [x * radius, y * radius]) }
}

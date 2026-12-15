// Pure editing of a map draft: painting a cell with a tool and the undo / redo
// history of the edits. The draft is only a proposal: the server validates the
// map it is given and decides what is kept.

const CELL_TOOLS = ["terrain", "wall", "city", "building"]

// Draft map with the cell (x, y) changed by +tool+; the same map when nothing
// changes or the cell is outside the grid. "start" toggles a start point.
export function paintCell(map, x, y, tool) {
  if (x < 0 || y < 0 || x >= map.width || y >= map.height) return map
  if (tool === "start") return toggleStart(map, x, y)
  const kind = tool === "eraser" ? "empty" : tool
  if (tool !== "eraser" && !CELL_TOOLS.includes(tool)) return map
  if (map.cells[y][x] === kind) return map
  const cells = map.cells.map((row, rowIndex) => (rowIndex === y ? row.map((value, column) => (column === x ? kind : value)) : row))
  return { ...map, cells }
}

function toggleStart(map, x, y) {
  const points = map.start_points ?? []
  const present = points.some(([px, py]) => px === x && py === y)
  const next = present ? points.filter(([px, py]) => !(px === x && py === y)) : [...points, [x, y]]
  return { ...map, start_points: next }
}

// History of a draft: what was edited (past), what is shown (present), what
// was undone (future).
export function startHistory(map) {
  return { past: [], present: map, future: [] }
}

// Applies one edit; an edit that changes nothing is not recorded, and a new
// edit forgets what had been undone.
export function edit(history, x, y, tool) {
  const next = paintCell(history.present, x, y, tool)
  if (next === history.present) return history
  return { past: [...history.past, history.present], present: next, future: [] }
}

export function undo(history) {
  if (history.past.length === 0) return history
  const past = history.past.slice(0, -1)
  return { past, present: history.past[history.past.length - 1], future: [history.present, ...history.future] }
}

export function redo(history) {
  if (history.future.length === 0) return history
  const [present, ...future] = history.future
  return { past: [...history.past, history.present], present, future }
}

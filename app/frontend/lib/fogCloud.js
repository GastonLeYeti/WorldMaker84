// The "never seen" fog drawn as a soft cloud: the edges facing a cell that is
// seen or visible fade out over a fraction of a cell, and a few static puffs
// lighten and darken the inside. Everything is derived from the fog states the
// server already sent (one state per cell); it adds no information and
// reveals no terrain. Static: nothing here animates.

const FEATHER_STEPS = 6
// Reach of the fade into the neighbouring cell, in cells, and its opacity at the edge.
const FEATHER_REACH = 0.4
const FEATHER_ALPHA = 0.6
// One puff every PUFF_PITCH cells; each puff is a stack of PUFF_LAYERS discs.
const PUFF_PITCH = 3
const PUFF_LAYERS = 5
const PUFF_LAYER_ALPHA = 0.05
const NEIGHBOURS = [[1, 0], [-1, 0], [0, 1], [0, -1]]

// Deterministic pseudo-random number in [0, 1) for a lattice point and a salt,
// so that the texture never changes between two draws.
export function noise(x, y, salt = 0) {
  const n = Math.sin(x * 127.1 + y * 311.7 + salt * 74.7) * 43758.5453
  return n - Math.floor(n)
}

function isUnseen(fog, x, y) {
  return fog[y]?.[x] === "unseen"
}

function forEachUnseen(fog, callback) {
  fog.forEach((row, y) => row.forEach((state, x) => state === "unseen" && callback(x, y)))
}

// A band of the fade along the edge of an unseen cell, on the side of
// the neighbour (dx, dy), +step+ bands away from the edge.
function featherBand(ctx, x, y, dx, dy, cell, step) {
  const thickness = (cell * FEATHER_REACH) / FEATHER_STEPS
  const offset = step * thickness
  const left = dx === 1 ? (x + 1) * cell + offset : dx === -1 ? x * cell - offset - thickness : x * cell
  const top = dy === 1 ? (y + 1) * cell + offset : dy === -1 ? y * cell - offset - thickness : y * cell
  const horizontal = dx !== 0
  ctx.fillRect(left, top, horizontal ? thickness : cell, horizontal ? cell : thickness)
}

// Fades the cloud out over the cells that border it.
function drawFeather(ctx, fog, cell, colour) {
  ctx.fillStyle = colour
  forEachUnseen(fog, (x, y) => {
    NEIGHBOURS.forEach(([dx, dy]) => {
      const inside = fog[y + dy]?.[x + dx] !== undefined
      if (!inside || isUnseen(fog, x + dx, y + dy)) return
      for (let step = 0; step < FEATHER_STEPS; step += 1) {
        const t = (step + 0.5) / FEATHER_STEPS
        ctx.globalAlpha = FEATHER_ALPHA * (1 - t) * (1 - t)
        featherBand(ctx, x, y, dx, dy, cell, step)
      }
    })
  })
  ctx.globalAlpha = 1
}

// Restricts the next drawing to the unseen cells.
function clipToUnseen(ctx, fog, cell) {
  ctx.beginPath()
  forEachUnseen(fog, (x, y) => ctx.rect(x * cell, y * cell, cell, cell))
  ctx.clip()
}

// A soft round puff: discs of decreasing size stacked at low opacity.
function drawPuff(ctx, cx, cy, radius, colour) {
  ctx.fillStyle = colour
  ctx.globalAlpha = PUFF_LAYER_ALPHA
  for (let layer = 0; layer < PUFF_LAYERS; layer += 1) {
    ctx.beginPath()
    ctx.arc(cx, cy, radius * (1 - layer * 0.16), 0, Math.PI * 2)
    ctx.fill()
  }
  ctx.globalAlpha = 1
}

// Puffs of two tones on a jittered lattice, only where the lattice point is itself unseen.
function drawPuffs(ctx, fog, cell, palette) {
  const rows = fog.length
  const columns = fog[0]?.length ?? 0
  ctx.save()
  clipToUnseen(ctx, fog, cell)
  for (let gy = 0; gy < rows + PUFF_PITCH; gy += PUFF_PITCH) {
    for (let gx = 0; gx < columns + PUFF_PITCH; gx += PUFF_PITCH) {
      const x = gx + (noise(gx, gy, 1) - 0.5) * PUFF_PITCH
      const y = gy + (noise(gx, gy, 2) - 0.5) * PUFF_PITCH
      if (!isUnseen(fog, Math.floor(x), Math.floor(y))) continue
      const radius = cell * (1.3 + noise(gx, gy, 3) * 1.2)
      const colour = noise(gx, gy, 4) < 0.5 ? palette.cloudLit : palette.cloudShade
      drawPuff(ctx, x * cell, y * cell, radius, colour)
    }
  }
  ctx.restore()
}

// Draws the soft parts of the cloud (fade and puffs) over the flat unseen cells.
// +fog+ is the server grid of states, +palette+ gives cloud, cloudLit, cloudShade.
export function drawFogCloud(ctx, fog, cell, palette) {
  drawFeather(ctx, fog, cell, palette.cloud)
  drawPuffs(ctx, fog, cell, palette)
}

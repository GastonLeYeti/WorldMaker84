import { fill } from "../lib/fill"

const ARROWS = {
  ArrowRight: [1, 0],
  ArrowLeft: [-1, 0],
  ArrowDown: [0, 1],
  ArrowUp: [0, -1],
}

// Accessible alternative to the canvas: the pawns and their cell as a text
// list. A pawn the user may move holds a button; the arrow keys ask for the
// adjacent cell (the server decides).
export default function MapTokenList({ tokens, role, labels, onMove }) {
  const handleKeyDown = (token) => (event) => {
    const step = ARROWS[event.key]
    if (!step) return
    event.preventDefault()
    onMove(token, token.x + step[0], token.y + step[1])
  }

  return (
    <ul className="map-island__tokens" aria-label={labels.token_list}>
      {tokens.map((token) => {
        const where = fill(labels.token_cell, { label: token.label, x: token.x + 1, y: token.y + 1 })
        const movable = role === "gm" || token.mine === true
        return (
          <li key={token.id} className="map-island__token" data-token-id={token.id} data-x={token.x} data-y={token.y}>
            {movable ? (
              <button type="button" className="ds-button ds-button--secondary" onKeyDown={handleKeyDown(token)} title={labels.move_hint}>
                {where}
              </button>
            ) : (
              <span>{where}</span>
            )}
          </li>
        )
      })}
    </ul>
  )
}

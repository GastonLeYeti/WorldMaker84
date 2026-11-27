import MapCanvas from "./MapCanvas"
import { fill } from "../lib/fill"

const BOX_WIDTH = 340
const BOX_HEIGHT = 320
const MAX_CELL = 24

// Side of a cell so that the whole draw fits the preview box.
function cellFor(map) {
  return Math.max(1, Math.min(MAX_CELL, Math.floor(BOX_WIDTH / map.width), Math.floor(BOX_HEIGHT / map.height)))
}

// Preview of a draw: the island's grid, and the seed of the draw. Nothing is
// drawn until the server has answered a draw.
export default function MapPreview({ labels, preview }) {
  return (
    <div className="map-generation__preview">
      {preview ? (
        <div role="img" aria-label={`${labels.preview} — ${fill(labels.seed, { seed: preview.seed })}`} className="map-generation__canvas">
          <MapCanvas map={preview.map} tokens={[]} cell={cellFor(preview.map)} role="gm" onDrop={() => {}} />
        </div>
      ) : (
        <div className="map-generation__canvas" />
      )}
      {preview && <span className="ds-chip">{fill(labels.seed, { seed: preview.seed })}</span>}
    </div>
  )
}

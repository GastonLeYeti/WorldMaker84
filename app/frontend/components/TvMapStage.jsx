import MapCanvas from "./MapCanvas"

const STAGE_WIDTH = 1200
const STAGE_HEIGHT = 380
const MIN_CELL = 8
const MAX_CELL = 96
// Pawn names are text of the screen: 24 px at least (token --t4).
const LABEL_SIZE = 24

// Side of a cell so that the whole grid fits the stage of the 1280 x 720 template.
function cellFor(map) {
  const fit = Math.floor(Math.min(STAGE_WIDTH / map.width, STAGE_HEIGHT / map.height))
  return Math.min(MAX_CELL, Math.max(MIN_CELL, fit))
}

// Public map of the TV screen: the canvas of the map island, read only. No
// role and no drop handler: no pawn can be dragged, and the region holds no
// control nor focusable element.
export default function TvMapStage({ map, tokens, label }) {
  return (
    <section className="tv-map ds-card" aria-label={label}>
      <MapCanvas map={map} tokens={tokens} cell={cellFor(map)} labelSize={LABEL_SIZE} animated={false} />
    </section>
  )
}

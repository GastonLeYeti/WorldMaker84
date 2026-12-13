import { fill } from "../../lib/fill"
import Icon from "./Icon"

// Display zoom of the map (50 % to 200 % in the steps its owner offers). A
// setting of this browser only: it changes no data and reaches no server.
// +zoom+ is a ratio (1 = 100 %); the owner says whether a further step exists.
export default function MapZoomControl({ zoom, canZoomIn, canZoomOut, onZoomIn, onZoomOut, labels }) {
  return (
    <div className="map-hud__zoom" role="group" aria-label={labels.zoom}>
      <button type="button" className="ds-icon-button" aria-label={labels.zoom_out} disabled={!canZoomOut} onClick={onZoomOut}>
        <Icon name="minus" />
      </button>
      <output className="map-hud__zoom-level" aria-live="polite" aria-label={labels.zoom}>
        {fill(labels.zoom_level, { percent: Math.round(zoom * 100) })}
      </output>
      <button type="button" className="ds-icon-button" aria-label={labels.zoom_in} disabled={!canZoomIn} onClick={onZoomIn}>
        <Icon name="plus" />
      </button>
    </div>
  )
}

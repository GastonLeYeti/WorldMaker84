import { fill } from "../lib/fill"
import Segmented from "./Segmented"
import MapPublication from "./MapPublication"

// Cells drawn on the map, in the order of the legend: [label key, swatch class].
const LEGEND_CELLS = [
  ["terrain", "terrain"],
  ["wall", "wall"],
  ["city", "city"],
  ["building", "building"],
]

// Bottom left panel of the table: the mode of the game, what the server says
// about the fog, and (game master only) the publication of the map. The mode is
// shown, never switched from here: Exploration is the only one available, and
// the combat segment says so. The fog is not served yet: an honest neutral
// state, no invented figure.
export function MapContextPanel({ partyId, role, mapPublished, labels }) {
  const hud = labels.hud
  return (
    <section className="map-hud__panel map-hud__context ds-plane ds-e2" aria-labelledby="map-hud-context-title">
      <h2 id="map-hud-context-title" className="map-hud__title">
        {hud.context_title}
      </h2>
      <div className="map-hud__block">
        <span id="map-hud-mode" className="map-hud__label">
          {hud.mode}
        </span>
        <Segmented
          labelledBy="map-hud-mode"
          describedBy="map-hud-mode-note"
          options={[
            ["exploration", hud.exploration],
            ["combat", hud.combat],
          ]}
          value="exploration"
          disabledValues={["combat"]}
          onChange={() => {}}
        />
        <p id="map-hud-mode-note" className="map-hud__note">
          {hud.combat_unavailable}
        </p>
      </div>
      <div className="map-hud__block">
        <span className="map-hud__label">{hud.vision}</span>
        <p className="map-hud__note">{hud.vision_unavailable}</p>
      </div>
      {role === "gm" && labels.publication && (
        <div className="map-hud__block">
          <span className="map-hud__label">{hud.actions}</span>
          <MapPublication partyId={partyId} initiallyPublished={mapPublished} labels={labels.publication} />
        </div>
      )}
    </section>
  )
}

// Right panel: the pawns of the table and their cell, as a titled plane. The
// list itself (and its keyboard moves) is MapTokenList, passed as children.
export function MapSelectionPanel({ count, labels, children }) {
  return (
    <section className="map-hud__panel map-hud__selection ds-plane ds-e2" aria-labelledby="map-hud-selection-title">
      <div className="map-hud__heading">
        <h2 id="map-hud-selection-title" className="map-hud__title">
          {labels.hud.selection_title}
        </h2>
        <span className="map-hud__count">{count}</span>
      </div>
      {count === 0 ? <p className="map-hud__note">{labels.hud.selection_empty}</p> : children}
    </section>
  )
}

// Bottom right plane: legend of the cells and zoom of the view. The zoom is a
// display setting of this browser only; it changes no data.
export function MapLegendPanel({ labels, zoom, canZoomIn, canZoomOut, onZoomIn, onZoomOut }) {
  const legend = labels.legend
  return (
    <section className="map-hud__panel map-hud__legend ds-plane ds-e1" aria-labelledby="map-hud-legend-title">
      <h2 id="map-hud-legend-title" className="map-hud__title">
        {legend.title}
      </h2>
      <ul className="map-hud__swatches">
        {LEGEND_CELLS.map(([key, swatch]) => (
          <li key={key}>
            <span className={`map-hud__swatch map-hud__swatch--${swatch}`} aria-hidden="true" />
            {legend[key]}
          </li>
        ))}
        <li>
          <span className="map-hud__swatch map-hud__swatch--start" aria-hidden="true" />
          {legend.start_point}
        </li>
      </ul>
      <div className="map-hud__zoom" role="group" aria-label={labels.hud.zoom}>
        <button type="button" className="ds-icon-button" aria-label={labels.hud.zoom_out} disabled={!canZoomOut} onClick={onZoomOut}>
          <svg className="ds-icon" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true" focusable="false">
            <path d="M5 12h14" />
          </svg>
        </button>
        <output className="map-hud__zoom-level" aria-live="polite" aria-label={labels.hud.zoom}>
          {fill(labels.hud.zoom_level, { percent: Math.round(zoom * 100) })}
        </output>
        <button type="button" className="ds-icon-button" aria-label={labels.hud.zoom_in} disabled={!canZoomIn} onClick={onZoomIn}>
          <svg className="ds-icon" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true" focusable="false">
            <path d="M12 5v14" />
            <path d="M5 12h14" />
          </svg>
        </button>
      </div>
    </section>
  )
}

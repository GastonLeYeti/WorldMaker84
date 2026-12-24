import { fill } from "../lib/fill"
import CombatModeToggle from "./combat/CombatModeToggle"
import MapZoomControl from "./combat/MapZoomControl"
import MapFogControls from "./MapFogControls"
import MapPublication from "./MapPublication"

// Cells drawn on the map, in the order of the legend: [label key, swatch class].
const LEGEND_CELLS = [
  ["terrain", "terrain"],
  ["wall", "wall"],
  ["city", "city"],
  ["building", "building"],
]

const combatStatus = (combat, labels) => (combat.phase === "placement" ? labels.placement_status : fill(labels.round_status, { round: combat.round }))

// Bottom left panel of the table: the mode of the game, what the server says
// about the fog, and (game master only) the publication of the map and the settings of the fog. The mode is
// shown, never switched from here: Exploration is the only one available, and
// the combat segment says so. The vision note only says who sees what: the
// fog itself is drawn by the map canvas.
// With +combatState+ ({ combat } once the combat screens are served) the mode
// follows the server: Combat during a combat, with its round, Exploration
// otherwise, with who starts one.
export function MapContextPanel({ partyId, role, mapPublished, labels, fog, combatState }) {
  const hud = labels.hud
  return (
    <section className="map-hud__panel map-hud__context ds-plane ds-e2" aria-labelledby="map-hud-context-title">
      <h2 id="map-hud-context-title" className="map-hud__title">
        {hud.context_title}
      </h2>
      <div className="map-hud__block">
        {combatState ? (
          <CombatModeToggle
            mode={combatState.combat ? "combat" : "exploration"}
            readOnly
            reason={combatState.combat ? combatStatus(combatState.combat, labels.combat) : role === "gm" ? labels.combat.start_hint : labels.combat.player_hint}
            onChange={() => {}}
            labels={hud}
          />
        ) : (
          <CombatModeToggle mode="exploration" combatAvailable={false} reason={hud.combat_unavailable} onChange={() => {}} labels={hud} />
        )}
      </div>
      <div className="map-hud__block">
        <span className="map-hud__label">{hud.vision}</span>
        <p className="map-hud__note">{hud.vision_unavailable}</p>
      </div>
      {role === "gm" && labels.fog_controls && fog && (
        <div className="map-hud__block map-hud__block--fog">
          <MapFogControls partyId={partyId} memory={fog.memory} vision={fog.vision} labels={labels.fog_controls} onMemory={fog.onMemory} onVision={fog.onVision} />
        </div>
      )}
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
      <MapZoomControl zoom={zoom} canZoomIn={canZoomIn} canZoomOut={canZoomOut} onZoomIn={onZoomIn} onZoomOut={onZoomOut} labels={labels.hud} />
    </section>
  )
}

const STATES = ["visible", "seen", "never"]

// What the three states of the fog look like on the map. The game master has no
// fog: their legend says so instead of listing states. Swatches are decorative,
// each state is named.
export default function FogLegend({ role, labels }) {
  return (
    <section className="fog-legend ds-plane ds-e1" aria-labelledby="fog-legend-title">
      <h2 id="fog-legend-title" className="fog-legend__title">
        {labels.title}
      </h2>
      {role === "gm" ? (
        <p className="fog-legend__note">{labels.game_master}</p>
      ) : (
        <ul className="fog-legend__list">
          {STATES.map((state) => (
            <li key={state}>
              <span className={`fog-legend__swatch fog-legend__swatch--${state}`} aria-hidden="true" />
              {labels[state]}
            </li>
          ))}
        </ul>
      )}
    </section>
  )
}

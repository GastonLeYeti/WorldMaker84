import paths from "../../lib/icon_paths.json"

// Inline stroke SVG icons of the island (never an emoji). The paths come from
// icon_paths.json, the file IconComponent (Rails) draws from too. Decorative:
// the accessible name always comes from the control that holds them.
export default function Icon({ name }) {
  return (
    <svg className="ds-icon" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true" focusable="false">
      {paths[name].map((d) => (
        <path key={d} d={d} />
      ))}
    </svg>
  )
}

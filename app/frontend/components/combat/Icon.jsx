// Inline stroke SVG icons of the combat components (never an emoji). Decorative:
// the accessible name always comes from the control that holds them.
const PATHS = {
  plus: ["M12 5v14", "M5 12h14"],
  minus: ["M5 12h14"],
  check: ["M5 12.5l4.5 4.5L19 7.5"],
  eye_off: ["M2.4 12s3.5-6.4 9.6-6.4S21.6 12 21.6 12s-3.5 6.4-9.6 6.4S2.4 12 2.4 12Z", "M12 14.6a2.6 2.6 0 1 0 0-5.2 2.6 2.6 0 0 0 0 5.2Z", "M4 4l16 16"],
  arrow_up: ["M12 19V6", "M6.4 11.6 12 6l5.6 5.6"],
  arrow_down: ["M12 5v13", "M6.4 12.4 12 18l5.6-5.6"],
  undo: ["M9 7 4.6 11.4 9 15.8", "M5 11.4h9a5 5 0 0 1 0 10h-3"],
  redo: ["M15 7l4.4 4.4L15 15.8", "M19 11.4h-9a5 5 0 0 0 0 10h3"],
  terrain: ["M3 19l6-9 4 5 3-4 5 8Z"],
  wall: ["M3.6 5.6h16.8v4.4H3.6Z", "M3.6 14h16.8v4.4H3.6Z", "M12 5.6V10", "M8 14v4.4", "M16 14v4.4"],
  city: ["M4 20V9l5-3 5 3v11", "M14 20V4l6 3v13", "M3 20h18"],
  building: ["M6 20V5h12v15", "M10 20v-5h4v5", "M9.4 8.6h.01", "M14.6 8.6h.01", "M9.4 12h.01", "M14.6 12h.01"],
  start: ["M6 21V4", "M6 4h11l-2.6 4L17 12H6"],
  eraser: ["M8 20 3.6 15.6a2 2 0 0 1 0-2.8l9-9a2 2 0 0 1 2.8 0L20.4 8.8a2 2 0 0 1 0 2.8L12 20Z", "M8 20h12", "M7 10.4 13.6 17"],
  swords: ["M4.6 4.4 14.6 14.4", "M19.4 4.4 9.4 14.4", "m13.4 16.1 1.3 1.3a2 2 0 0 0 2.8-2.8l-1.3-1.3", "m10.6 16.1-1.3 1.3a2 2 0 0 1-2.8-2.8l1.3-1.3"],
  alert: ["M12 21a9 9 0 1 0 0-18 9 9 0 0 0 0 18Z", "M12 8v5", "M12 16.5v.01"],
  refresh: ["M19.6 11.2A7.6 7.6 0 1 0 17.4 16.6", "M19.8 4.8v6.4h-6.4"],
}

export default function Icon({ name }) {
  return (
    <svg className="ds-icon" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true" focusable="false">
      {PATHS[name].map((d) => (
        <path key={d} d={d} />
      ))}
    </svg>
  )
}

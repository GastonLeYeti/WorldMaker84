// Silhouette of a die in the colour and finish of a player: decorative, the
// colour name and the finish are always written next to it.
export default function DieSwatch({ color, finish, offline = false }) {
  return <span className={`dice-swatch dice-hue--${color}${offline ? " dice-swatch--offline" : ""}`} data-finish={finish} aria-hidden="true" />
}

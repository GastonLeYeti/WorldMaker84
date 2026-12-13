// Banner of the TV screen about the life of its link, with no control.
//   kind "ending_soon": "fin du mode TV dans 1 h". The status region is always
//     present so that assistive technologies announce the banner when it
//     appears (`visible`).
//   kind "not_found": the link is unknown or expired; nothing of the party shows.
export default function TvExpiryBanner({ kind = "ending_soon", visible = true, labels }) {
  if (kind === "not_found") {
    return (
      <section className="tv-expiry ds-card ds-e2" aria-labelledby="tv-expiry-title">
        <p id="tv-expiry-title" className="tv-expiry__title">{labels.not_found_title}</p>
        <p className="tv-expiry__hint">{labels.not_found_hint}</p>
      </section>
    )
  }
  return (
    <div className="tv-screen__status" role="status">
      {visible && <p className="tv-screen__ending-soon">{labels.ending_soon}</p>}
    </div>
  )
}

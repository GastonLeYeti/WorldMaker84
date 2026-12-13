// Header of the TV screen: the name of the party and its game mode, in large
// print. Strict reading: no control, nothing the server did not send.
//   mode: "combat" | "exploration"
export default function TvHeader({ partyName, mode, labels }) {
  const combat = mode === "combat"
  return (
    <header className="tv-header ds-card ds-e1">
      <h1 className="tv-header__name">{partyName}</h1>
      <span className={`tv-header__mode ds-chip${combat ? " ds-chip--accent" : ""}`}>
        <span className="ds-visually-hidden">{labels.mode} : </span>
        {combat ? labels.combat : labels.exploration}
      </span>
    </header>
  )
}

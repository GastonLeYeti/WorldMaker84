import InitiativeOrder from "../combat/InitiativeOrder"

// Initiative band of the TV screen: names, order and current turn only. Only
// those fields are passed on, so no score, hit point or state can reach the
// screen even if the server sent one.
export default function TvInitiativeBand({ round, participants, labels }) {
  const names = participants.map(({ id, name, kind, current }) => ({ id, name, kind, current }))
  return (
    <div className="tv-band">
      <InitiativeOrder round={round} participants={names} labels={labels} size="tv" />
    </div>
  )
}

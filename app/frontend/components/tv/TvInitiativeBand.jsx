import InitiativeOrder from "../combat/InitiativeOrder"

// Initiative band of the TV screen: names, order and current turn only. The
// server does not send hit points nor states to the TV, and this band keeps
// only what it may show even if one slipped in (names, order, initiative).
export default function TvInitiativeBand({ round, participants, labels }) {
  const names = participants.map(({ id, name, kind, initiative, current }) => ({ id, name, kind, initiative, current }))
  return (
    <div className="tv-band">
      <InitiativeOrder round={round} participants={names} labels={labels} size="tv" />
    </div>
  )
}

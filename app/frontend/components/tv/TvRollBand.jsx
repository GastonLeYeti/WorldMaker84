import RollHistory from "../dice/RollHistory"

// What the TV may show of a roll: who, what, the dice and the total. Never the
// Defense of a target nor the verdict of an attack (game master and player only).
function forTv({ id, who, kind, result }) {
  const visible = { ...result }
  delete visible.defense
  delete visible.verdict
  return { id, who, kind, result: visible }
}

// Roll band of the TV screen: the history of the rolls in large print.
export default function TvRollBand({ entries, labels }) {
  return (
    <div className="tv-band">
      <RollHistory entries={entries.map(forTv)} labels={labels} size="tv" headingLevel={2} />
    </div>
  )
}

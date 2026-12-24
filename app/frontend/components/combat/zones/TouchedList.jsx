import Pawn from "../Pawn"

// Word that tells a touched pawn apart: the viewer himself, the attacker (seen
// by the game master), one of his camp or a foe.
function relation(token, attacker) {
  if (token.id === attacker?.id) return token.mine ? "self" : "attacker"
  return (token.kind === "hostile") === (attacker?.kind === "hostile") ? "ally" : "foe"
}

// The touched pawns by name, each with its relation to the +attacker+ in words.
// +action+ (optional) renders what may be done about one of them.
export default function TouchedList({ tokens, attacker, labels, action }) {
  if (tokens.length === 0) return <p className="zone-panel__fixed">{labels.nobody}</p>
  return (
    <ul className="zone-touched">
      {tokens.map((token) => (
        <li key={token.id}>
          <Pawn kind={token.kind} initial={token.name} size={32} />
          <span className="zone-touched__name">{token.name}</span>
          <span className={`ds-chip ${relation(token, attacker) === "foe" ? "" : "ds-chip--warning"}`.trim()}>{labels.relations[relation(token, attacker)]}</span>
          {action?.(token)}
        </li>
      ))}
    </ul>
  )
}

import { fill } from "../../lib/fill"
import { plural } from "../../lib/plural"
import Pawn from "./Pawn"
import SecretBadge from "./SecretBadge"

// A target of the acting character: who, how far, which kind of range. Targeted
// ("targeted") or area ("area"). A targeted target that the players cannot see
// is written "out of sight". Distance and visibility are the server's.
//   target: { name, kind, distance, mode, visible, secret?, defense?, hp?: { current, max } }
//   secretLabels: only when the target is secret (game master view)
export default function TargetCard({ target, labels, secretLabels, selected = false }) {
  const { name, kind, distance, mode, visible, secret, defense, hp } = target
  return (
    <article className={`target-card ds-card ds-e2${selected ? " ds-card--selected" : ""}`} aria-label={name}>
      <Pawn kind={kind} initial={name} size={40} state={secret ? "secret" : "present"} />
      <div className="target-card__body">
        <h3 className="target-card__name">{name}</h3>
        <p className="target-card__meta">
          <span className="ds-chip">{labels[mode]}</span>
          <span className="target-card__distance">{plural(labels.distance, distance)}</span>
          {!visible && <span className="ds-chip ds-chip--warning">{labels.out_of_sight}</span>}
          {selected && <span className="ds-chip ds-chip--accent">{labels.selected}</span>}
          {secret && secretLabels && <SecretBadge labels={secretLabels} />}
        </p>
        {(defense != null || hp) && (
          <p className="target-card__stats">
            {defense != null && <span>{fill(labels.defense, { value: defense })}</span>}
            {hp && <span>{fill(labels.hp, hp)}</span>}
          </p>
        )}
      </div>
    </article>
  )
}

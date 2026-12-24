import { fill } from "../../lib/fill"
import HpMeter from "./HpMeter"
import Icon from "./Icon"
import Pawn from "./Pawn"

// Turn order of a combat: the round, then one row per participant in the order
// the server computed (initiative, then Dexterity). The server alone decides
// the order, the current turn, the ties and the hit points; this component only
// shows them.
//   participants: [{ id, name, kind, initiative?, current?, tie?, hp?: { current, max, state } }]
//   (no initiative: the total is not shown, as for a player who never gets it)
//   showHp: game master only (the server omits hp elsewhere; the TV never shows it)
//   status: word shown instead of the round (the placement phase)
//   size: "default" or "tv" (large characters, names only)
//   onMove(id, "earlier" | "later"): the game master reorders a perfect tie
export default function InitiativeOrder({ round, participants, labels, status, showHp = false, size = "default", onMove }) {
  const tv = size === "tv"
  const hpShown = showHp && !tv
  const canMove = Boolean(onMove) && !tv
  return (
    <section className={`initiative-order ds-plane ds-e2${tv ? " initiative-order--tv" : ""}`} aria-labelledby="initiative-order-title">
      <div className="initiative-order__heading">
        <h2 id="initiative-order-title" className="initiative-order__title">
          {labels.title}
        </h2>
        <span className="ds-chip ds-chip--accent">{status ?? fill(labels.round, { round })}</span>
      </div>
      {participants.length === 0 ? (
        <p className="initiative-order__empty">{labels.empty}</p>
      ) : (
        <ol className="initiative-order__list">
          {participants.map((participant, index) => (
            <Row key={participant.id} participant={participant} neighbours={[participants[index - 1], participants[index + 1]]} labels={labels} showHp={hpShown} canMove={canMove} tv={tv} onMove={onMove} />
          ))}
        </ol>
      )}
      {canMove && participants.some((participant) => participant.tie) && <p className="initiative-order__hint">{labels.tie_hint}</p>}
    </section>
  )
}

function Row({ participant, neighbours: [before, after], labels, showHp, canMove, tv, onMove }) {
  const { id, name, kind, initiative, current, tie, hp } = participant
  const inGroup = (other) => Boolean(tie) && other?.tie === tie
  return (
    <li className={`initiative-order__row${current ? " initiative-order__row--current" : ""}`} aria-current={current ? "step" : undefined}>
      <Pawn kind={kind} initial={name} size={tv ? 48 : 36} />
      <span className="initiative-order__name">
        {name}
        {current && <span className="ds-visually-hidden"> — {labels.current}</span>}
      </span>
      {tie && <span className="ds-chip ds-chip--warning">{labels.tie}</span>}
      {!tv && initiative != null && (
        <span className="initiative-order__total" aria-label={fill(labels.initiative, { total: initiative })}>
          {initiative}
        </span>
      )}
      {showHp && hp && <HpMeter current={hp.current} max={hp.max} state={hp.state} labels={labels} />}
      {canMove && tie && (
        <span className="initiative-order__moves">
          <button type="button" className="ds-icon-button" aria-label={fill(labels.move_earlier, { name })} disabled={!inGroup(before)} onClick={() => onMove(id, "earlier")}>
            <Icon name="arrow_up" />
          </button>
          <button type="button" className="ds-icon-button" aria-label={fill(labels.move_later, { name })} disabled={!inGroup(after)} onClick={() => onMove(id, "later")}>
            <Icon name="arrow_down" />
          </button>
        </span>
      )}
    </li>
  )
}

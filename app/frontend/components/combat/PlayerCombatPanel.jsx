import { combatUrls, sendJson } from "../../lib/combatRequests"
import ActionToggles from "./ActionToggles"
import HpMeter from "./HpMeter"
import InitiativeOrder from "./InitiativeOrder"
import MovementMeter from "./MovementMeter"

// Combat as a player sees it: the order (names only), the round and, when his
// character fights, "your turn", his hit points and state, his actions (he
// checks them) and, during his turn, the cells left. Everything comes from
// the server: the table projection and his own values (`me`).
export default function PlayerCombatPanel({ partyId, combat, me, labels, onMe, onError }) {
  const current = combat.participants.find((participant) => participant.current)
  const myTurn = Boolean(me && current && current.id === me.participant_id)
  const placement = combat.phase === "placement"
  const rows = combat.participants.map(({ id, name, kind, current: isCurrent }) => ({ id, name, kind, current: isCurrent }))

  const setAction = async (field, used) => {
    onError("")
    const result = await sendJson("PATCH", combatUrls(partyId).participant(me.participant_id), { [field]: used })
    if (result.ok && result.data?.actions) onMe({ actions: result.data.actions })
    else if (!result.ok) onError(result.reason || labels.failed)
  }

  return (
    <section className="map-hud__panel combat-panel ds-plane ds-e2" aria-labelledby="player-combat-title">
      <div className="map-hud__heading">
        <h2 id="player-combat-title" className="map-hud__title">
          {labels.title}
        </h2>
        {myTurn && <span className="ds-chip ds-chip--accent">{labels.your_turn}</span>}
      </div>
      <InitiativeOrder round={combat.round} participants={rows} labels={labels.initiative_order} status={placement ? labels.placement : undefined} />
      {placement && <p className="map-hud__note">{me ? labels.placement_player_hint : labels.placement_wait}</p>}
      {me && (
        <div className="combat-panel__block">
          <span className="map-hud__label">{labels.hit_points_title}</span>
          <HpMeter current={me.hit_points.current} max={me.hit_points.max} state={me.hit_points.state} labels={labels.initiative_order} />
          <ActionToggles disabled={placement} actions={me.actions} labels={labels} onChange={setAction} />
          {myTurn && <MovementMeter remaining={me.movement.remaining} total={me.movement.max} labels={labels.movement} />}
        </div>
      )}
    </section>
  )
}

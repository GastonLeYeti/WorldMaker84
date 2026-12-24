import { useId, useState } from "react"
import { fill } from "../../lib/fill"
import { plural } from "../../lib/plural"
import { cellKey, gridDistance } from "../../lib/zoneShapes"
import Pawn from "./Pawn"
import Compass from "./zones/Compass"
import TouchedList from "./zones/TouchedList"
import ZoneGlyph from "./zones/ZoneGlyph"
import ZoneLegend from "./zones/ZoneLegend"

// Weapon, aim and effect of the attack of the acting fighter. The weapons, the
// range, the targets and the touched cells are the server's. A player shows his
// aim to the game master with +canShow+; nobody else gets it.
export default function AttackPanel({ tactics, canShow, labels, onError }) {
  const selectId = useId()
  const { weapons, weapon, chooseWeapon, fighter } = tactics
  return (
    <section className="map-hud__panel attack-panel ds-plane ds-e2" aria-labelledby="attack-panel-title">
      <h2 id="attack-panel-title" className="map-hud__title">{canShow ? labels.title : fill(labels.title_of, { name: fighter.token.name })}</h2>
      {weapons?.length === 0 ? <p className="map-hud__note">{labels.no_weapon}</p> : (
        <div className="ds-field">
          <label htmlFor={selectId} className="ds-field__label">{labels.weapon}</label>
          <select id={selectId} className="ds-field__input" value={weapon?.id ?? ""} disabled={!weapons} onChange={(event) => chooseWeapon(Number(event.target.value) || null)}>
            <option value="">{labels.no_choice}</option>
            {(weapons ?? []).map((entry) => <option key={entry.id} value={entry.id}>{entry.name}</option>)}
          </select>
        </div>
      )}
      {weapon ? <Aiming key={weapon.id} tactics={tactics} canShow={canShow} labels={labels} onError={onError} /> : (
        <>
          <p className="map-hud__note">{labels.choose_hint}</p>
          <ZoneLegend labels={labels.legend} states={["reach"]} />
        </>
      )}
    </section>
  )
}

function Aiming({ tactics, canShow, labels, onError }) {
  const { weapon, directional, aim, targets, inRange, refusal, touched, cells, range, fighter } = tactics
  return (
    <>
      <WeaponFacts weapon={weapon} range={weapon.area_shape && directional ? weapon.area_size : (weapon.range ?? 1)} labels={labels} />
      {directional ? <div className="attack-panel__block"><Compass direction={aim.direction} onFace={aim.face} attacker={fighter.token} labels={labels} /></div>
        : range && <TargetList targets={targets} aim={aim} origin={fighter.token} labels={labels} />}
      {canShow && <ShowAim tactics={tactics} labels={labels} onError={onError} />}
      <section className="attack-panel__block" aria-labelledby="attack-outcome-title">
        <h3 id="attack-outcome-title" className="map-hud__label">{labels.outcome}</h3>
        <div className="zone-panel__facts">
          <span className={`ds-chip ds-chip--${inRange ? "success" : "danger"}`}>{inRange ? labels.in_range : labels[refusal]}</span>
          {inRange && <span className="ds-chip">{plural(labels.touched_count, cells.length)}</span>}
        </div>
        {!canShow && !inRange && <p className="map-hud__note">{labels.refusals[refusal]}</p>}
        <TouchedList tokens={touched} attacker={fighter.token} labels={labels} />
      </section>
      <p className="map-hud__note">{directional ? labels.help_direction : labels.help_cell}</p>
      <ZoneLegend labels={labels.legend} states={directional ? ["touched", "pawn", "out"] : ["range", "target", "aim", "touched", "pawn", "out"]} />
    </>
  )
}

function WeaponFacts({ weapon, range, labels }) {
  const shape = weapon.area_shape
  return (
    <div className="zone-panel__facts">
      {weapon.damage && <span className="ds-chip">{fill(labels.damage, { damage: weapon.damage })}</span>}
      <span className="ds-chip">{plural(labels.range, range)}</span>
      {shape
        ? <span className="ds-chip attack-panel__shape"><ZoneGlyph shape={shape} size={weapon.area_size} box={18} />{shape === "cell" ? labels.shapes.cell.name : `${labels.shapes[shape].name} ${weapon.area_size}`}</span>
        : <span className="ds-chip">{labels.targeted}</span>}
    </div>
  )
}

// The possible targets as buttons: the keyboard and touch way to aim at one.
function TargetList({ targets, aim, origin, labels }) {
  return (
    <div className="attack-panel__block" role="group" aria-label={labels.targets}>
      <span className="map-hud__label">{labels.targets}</span>
      {targets.length === 0 && <p className="map-hud__note">{labels.no_target}</p>}
      {targets.map((target) => (
        <button key={target.id} type="button" className="attack-target" aria-pressed={aim.aim && cellKey(aim.aim) === cellKey(target) ? "true" : "false"} onClick={() => aim.fixAt({ x: target.x, y: target.y })}>
          <Pawn kind={target.kind} initial={target.name} size={32} />
          <span className="attack-target__name">{target.name}</span>
          <span className="attack-target__distance">{plural(labels.distance, gridDistance(origin, target))}</span>
        </button>
      ))}
    </div>
  )
}

// Sends the aim to the game master. The confirmation goes away as soon as the
// aim or the pawn of the attacker changes. The button says why it is disabled.
function ShowAim({ tactics, labels, onError }) {
  const { aim, directional, inRange, refusal, ready, showAim, fighter } = tactics
  const statusId = useId()
  const place = `${cellKey(fighter.token)}|${directional ? aim.direction : aim.aim && cellKey(aim.aim)}`
  const [sent, setSent] = useState(null)
  const [busy, setBusy] = useState(false)
  if (sent && sent !== place) setSent(null)
  const show = async () => {
    onError("")
    setBusy(true)
    const result = await showAim()
    setBusy(false)
    if (result.ok) setSent(place)
    else onError(result.reason || labels.failed)
  }
  const status = inRange ? (sent ? labels.shown : labels.show_hint) : labels.refusals[refusal]
  return (
    <div className="attack-panel__block">
      <button type="button" className="ds-button ds-button--primary" disabled={busy || !ready || !inRange} aria-describedby={statusId} onClick={show}>{labels.show}</button>
      <p id={statusId} className="map-hud__note" role="status">{status}</p>
    </div>
  )
}

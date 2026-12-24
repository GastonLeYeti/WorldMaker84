import { useEffect, useRef } from "react"
import { prefersReducedMotion } from "../../lib/cssToken"
import { fill } from "../../lib/fill"
import { plural } from "../../lib/plural"
import SecretBadge from "./SecretBadge"
import TouchedList from "./zones/TouchedList"

// Aim a player has just shown, game master only: the weapon, the touched cells
// and every touched pawn, hidden ones included, so that he applies the damage
// by hand. The column scrolls to it when it arrives, the focus stays. +onPick+ selects a participant in the combat panel.
//   aim: { participant_id, weapon, cell, direction, cells, touched }
export default function ShownAimPanel({ aim, combat, labels, secretLabels, onPick, onClose }) {
  const panel = useRef(null)
  useEffect(() => {
    panel.current.scrollIntoView?.({ block: "nearest", behavior: prefersReducedMotion() ? "auto" : "smooth" })
  }, [aim])
  const name = combat.participants.find(({ id }) => id === aim.participant_id)?.name ?? ""
  const touched = aim.touched.map((entry) => ({
    id: entry.creature_token_id ? `creature-${entry.creature_token_id}` : `character-${entry.character_id}`,
    participantId: entry.participant_id,
    name: entry.name,
    kind: entry.creature_token_id ? "hostile" : "player",
  }))
  const attacker = touched.find(({ participantId }) => participantId === aim.participant_id) ?? { kind: "player" }
  return (
    <section ref={panel} className="map-hud__panel attack-panel ds-plane ds-e2" aria-labelledby="shown-aim-title">
      <h2 id="shown-aim-title" className="map-hud__title">{fill(labels.shown_title, { name })}</h2>
      <SecretBadge labels={secretLabels} />
      <div className="zone-panel__facts">
        <span className="ds-chip">{aim.weapon.name}</span>
        {aim.weapon.damage && <span className="ds-chip">{fill(labels.damage, { damage: aim.weapon.damage })}</span>}
        <span className="ds-chip">{plural(labels.touched_count, aim.cells.length)}</span>
      </div>
      <TouchedList
        tokens={touched}
        attacker={attacker}
        labels={labels}
        action={({ participantId, name: touchedName }) => participantId
          ? <button type="button" className="ds-button ds-button--secondary attack-panel__pick" onClick={() => onPick(participantId)} aria-label={fill(labels.pick_label, { name: touchedName })}>{labels.pick}</button>
          : <span className="ds-chip">{labels.not_fighting}</span>}
      />
      <button type="button" className="ds-button ds-button--secondary" onClick={onClose}>{labels.close}</button>
      <p className="ds-visually-hidden" role="status">{fill(labels.shown_announcement, { name, weapon: aim.weapon.name, count: touched.length })}</p>
    </section>
  )
}

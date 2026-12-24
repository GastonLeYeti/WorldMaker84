import { fill } from "../../lib/fill"

// Polite live region announcing whose turn it is: "Round 2 : tour de Brom",
// or "C'est votre tour" for the player whose character plays, and the end of
// the combat. Always rendered, so that assistive technologies announce every
// change of its text.
export default function TurnAnnouncer({ combat, me, wasActive, labels }) {
  const current = combat?.participants.find((participant) => participant.current)
  let text = ""
  if (current && me && current.id === me.participant_id) text = fill(labels.your_turn_announcement, { round: combat.round })
  else if (current) text = fill(labels.announcement, { round: combat.round, name: current.name })
  else if (combat?.phase === "placement") text = me ? labels.placement_player_hint : labels.placement_announcement
  else if (!combat && wasActive) text = labels.ended
  return (
    <p className="ds-visually-hidden" role="status" aria-live="polite">
      {text}
    </p>
  )
}

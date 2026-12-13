import { useId } from "react"
import { fill } from "../../lib/fill"
import Segmented from "../Segmented"

const ANSWERS = [["present", "answer_yes"], ["absent", "answer_no"], ["maybe", "answer_maybe"]]
const COUNTS = [["present", "count_yes"], ["absent", "count_no"], ["maybe", "count_maybe"], ["no_response", "count_none"]]

// Answer of a player to a proposed session: Yes, No or Maybe (aria-pressed),
// and the count of the answers of the table. The server records and counts;
// nothing here reminds a player: the game master only sees the count.
//   current: "present" | "absent" | "maybe" | null (no answer yet)
//   counts: { present, absent, maybe, no_response }
//   onAnswer(status)
export default function PresenceResponse({ current = null, counts, labels, onAnswer, disabled = false }) {
  const groupId = useId()
  const options = ANSWERS.map(([status, key]) => [status, labels[key]])
  return (
    <div className="presence-response">
      <span id={groupId} className="presence-response__group">{labels.group}</span>
      <Segmented labelledBy={groupId} options={options} value={current} onChange={onAnswer} disabledValues={disabled ? ANSWERS.map(([status]) => status) : []} />
      <ul className="presence-response__counts" aria-label={labels.counts}>
        {COUNTS.map(([key, text]) => (
          <li key={key} className="ds-chip ds-tabular">{fill(labels[text], { count: counts[key] ?? 0 })}</li>
        ))}
      </ul>
    </div>
  )
}

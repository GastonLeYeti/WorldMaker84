import { fill } from "../lib/fill"

const STATUS_TONES = { present: "success", maybe: "accent", absent: "danger" }

// Counts of the answers, one chip per status, "no answer" apart from "absent".
export function AnswerCounts({ session, labels }) {
  const counts = [["present", "present"], ["maybe", "maybe"], ["absent", "absent"], ["no_response", "none"]]
  return (
    <ul className="planning-session__counts">
      {counts.map(([key, tone]) => (
        <li key={key} className={`planning-session__count planning-session__count--${tone}`}>
          {fill(labels[`count_${key}`], { count: session.counts[key] })}
        </li>
      ))}
    </ul>
  )
}

// Who answered what: pseudo and a written status. "No answer" has its own
// text, distinct from "absent". Read only: nobody answers for another member.
export function MemberAnswers({ session, labels }) {
  return (
    <ul className="planning-session__members" aria-label={labels.members_title}>
      {session.members.map((member) => {
        const status = member.status ?? "no_response"
        return (
          <li key={member.readable_id} className="planning-session__member">
            <span className="planning-session__pseudo">{member.pseudo}</span>{" "}
            <span className={`planning-session__status planning-session__status--${STATUS_TONES[status] || "none"}`}>
              {labels[`status_${status}`]}
            </span>
          </li>
        )
      })}
    </ul>
  )
}

import { useEffect, useRef } from "react"
import { dateParts, formatTime } from "../lib/planningDates"
import { fill } from "../lib/fill"
import { useSlide } from "../lib/useSlide"
import PlanningAnswerControl from "./PlanningAnswerControl"

const STATUS_TONES = { present: "success", maybe: "accent", absent: "danger" }

// Where and how long, from the server's location key and duration.
function meta(session, labels) {
  const place = session.location === "other" ? session.location_details : labels[`location_${session.location}`]
  return [place, fill(labels.duration, { minutes: session.duration_minutes })].filter(Boolean).join(" · ")
}

// Counts of the answers, one chip per status, "no answer" apart from "absent".
function Counts({ session, labels }) {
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
function Members({ session, labels }) {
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

// One upcoming session. A player always answers; the game master does too once
// the page provides the texts of the cancellation popup (+gmLabels+).
function SessionCard({ session, answer, labels, gmLabels, onAnswered, onCancelled, announce }) {
  const date = dateParts(session.starts_at)
  const isGm = session.role === "gm"
  const current = answer ?? session.own_status
  return (
    <li className="ds-card planning-session" data-session-id={session.id} data-slide={session.id}>
      <div className="planning-session__head">
        <div className="planning-session__date" aria-hidden="true">
          <span className="planning-session__weekday">{date.weekday}</span>
          <span className="planning-session__day">{date.day}</span>
          <span className="planning-session__month">{date.month}</span>
        </div>
        <div className="planning-session__body">
          <div className="planning-session__line">
            <span className={`ds-chip${isGm ? " ds-chip--accent" : ""}`}>{isGm ? labels.role_gm : labels.role_player}</span>{" "}
            <time className="planning-session__time" dateTime={session.starts_at}>{formatTime(session.starts_at)}</time>{" "}
          </div>
          <h3 className="planning-session__table">{session.party.name}</h3>
          <p className="planning-session__meta">{meta(session, labels)}</p>
        </div>
      </div>
      {(!isGm || gmLabels) && (
        <PlanningAnswerControl
          session={session}
          current={current}
          labels={labels}
          gmLabels={isGm ? gmLabels : undefined}
          onAnswered={onAnswered}
          onCancelled={onCancelled}
          announce={announce}
        />
      )}
      <Counts session={session} labels={labels} />
      <Members session={session} labels={labels} />
    </li>
  )
}

// Upcoming sessions of every table, soonest first (the server orders them).
// +notice+ confirms a cancellation: the card is gone, so the heading of the
// list takes the focus.
export default function PlanningSessionList({ status, sessions, answers, labels, gmLabels, notice = "", onAnswered, onCancelled, announce }) {
  const titleRef = useRef(null)
  const listRef = useSlide()

  useEffect(() => {
    if (notice) titleRef.current.focus()
  }, [notice])

  return (
    <section className="planning-list" aria-labelledby="planning-upcoming-title">
      <h2 ref={titleRef} id="planning-upcoming-title" className="planning-list__title" tabIndex={-1}>
        {labels.upcoming_title}
        {status === "ready" && <span className="planning-list__count">{sessions.length}</span>}
      </h2>
      <p className="planning-list__notice" role="status">{notice}</p>
      {status === "error" && <p className="planning-list__message" role="alert">{labels.load_error}</p>}
      {status === "ready" && sessions.length === 0 && <p className="planning-list__message">{labels.empty}</p>}
      <ul ref={listRef} className="planning-list__items">
        {sessions.map((session) => (
          <SessionCard
            key={session.id}
            session={session}
            answer={answers[session.id]}
            labels={labels}
            gmLabels={gmLabels}
            onAnswered={onAnswered}
            onCancelled={onCancelled}
            announce={announce}
          />
        ))}
      </ul>
    </section>
  )
}

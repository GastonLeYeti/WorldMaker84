import { useEffect, useRef } from "react"
import { formatTime } from "../lib/planningDates"
import { sessionMeta } from "../lib/sessionMeta"
import { useSlide } from "../lib/useSlide"
import PlanningAnswerControl from "./PlanningAnswerControl"
import { AnswerCounts, MemberAnswers } from "./PlanningAnswers"
import PlanningDateBlock from "./PlanningDateBlock"

// One upcoming session. A player always answers; the game master does too once
// the page provides the texts of the cancellation popup (+gmLabels+).
function SessionCard({ session, answer, labels, gmLabels, onAnswered, onCancelled, announce }) {
  const isGm = session.role === "gm"
  const current = answer ?? session.own_status
  return (
    <li className="ds-card planning-session" data-session-id={session.id} data-slide={session.id}>
      <div className="planning-session__head">
        <PlanningDateBlock startsAt={session.starts_at} />
        <div className="planning-session__body">
          <div className="planning-session__line">
            <span className={`ds-chip${isGm ? " ds-chip--accent" : ""}`}>{isGm ? labels.role_gm : labels.role_player}</span>{" "}
            <time className="planning-session__time" dateTime={session.starts_at}>{formatTime(session.starts_at)}</time>{" "}
          </div>
          <h3 className="planning-session__table">{session.party.name}</h3>
          <p className="planning-session__meta">{sessionMeta(session, labels)}</p>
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
      <AnswerCounts session={session} labels={labels} />
      <MemberAnswers session={session} labels={labels} />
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

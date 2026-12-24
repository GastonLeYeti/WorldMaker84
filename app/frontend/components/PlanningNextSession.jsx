import { useState } from "react"
import { fill } from "../lib/fill"
import { formatDay, formatTime } from "../lib/planningDates"
import { readNextSession } from "../lib/planningRequests"
import { sessionMeta } from "../lib/sessionMeta"
import PlanningAnswerControl from "./PlanningAnswerControl"
import { AnswerCounts, MemberAnswers } from "./PlanningAnswers"
import PlanningDateBlock from "./PlanningDateBlock"

// When, where and by whom, in the time zone of the browser.
function When({ session, gameMaster, labels }) {
  return (
    <div className="planning-session__head">
      <PlanningDateBlock startsAt={session.starts_at} />
      <div className="planning-session__body">
        <p className="next-session__when">
          <time dateTime={session.starts_at}>{formatDay(session.starts_at)}, {formatTime(session.starts_at)}</time>
        </p>
        <p className="planning-session__meta">{sessionMeta(session, labels)}</p>
        {gameMaster && <p className="planning-session__meta">{fill(labels.proposed_by, { pseudo: gameMaster })}</p>}
      </div>
    </div>
  )
}

// "Prochaine séance" of a player's Partie tab: the next session of this party
// only, the player's own answer and the answers of the whole table, game
// master included. +session+ comes with the page and is read again from the
// server after an answer: nothing is counted nor filtered here.
export default function PlanningNextSession({ partyId, session: initialSession, gameMaster, labels }) {
  const [session, setSession] = useState(initialSession)
  const [answer, setAnswer] = useState(initialSession?.own_status ?? null)
  const [error, setError] = useState("")

  const onAnswered = async (_id, status) => {
    setAnswer(status)
    const result = await readNextSession(partyId)
    if (!result.ok) return
    setSession(result.session)
    setAnswer(result.session?.own_status ?? null)
  }

  if (!session) return <p className="planning-list__message">{labels.empty}</p>

  return (
    <div className="next-session" data-session-id={session.id}>
      <When session={session} gameMaster={gameMaster} labels={labels} />
      <div className="next-session__answer">
        <p className="next-session__state" role="status">{labels[`state_${answer ?? "none"}`]}</p>
        <PlanningAnswerControl
          session={session}
          current={answer}
          labels={labels}
          onAnswered={onAnswered}
          announce={(message, failed) => setError(failed ? message : "")}
        />
        <p className="next-session__error" role="alert">{error}</p>
      </div>
      <AnswerCounts session={session} labels={labels} />
      <MemberAnswers session={session} labels={labels} />
    </div>
  )
}

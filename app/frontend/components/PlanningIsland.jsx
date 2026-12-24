import { useCallback, useState } from "react"
import { fill } from "../lib/fill"
import { formatDay, monthOf, shiftMonth } from "../lib/planningDates"
import { useMonthSessions, useUpcomingSessions } from "../lib/planningData"
import PlanningCalendar from "./PlanningCalendar"
import PlanningSessionList from "./PlanningSessionList"

// Block that points to the notification settings of the Profile page.
function NotifyBlock({ labels, profilePath }) {
  return (
    <aside className="planning-notify" aria-labelledby="planning-notify-title">
      <div>
        <h2 id="planning-notify-title" className="planning-notify__title">{labels.notify_title}</h2>
        <p className="planning-notify__body">{labels.notify_body}</p>
        <a className="planning-notify__link" href={profilePath}>{labels.notify_link}</a>
      </div>
    </aside>
  )
}

// Planning screen: monthly calendar and upcoming sessions of every table of
// the account. Everything shown comes from the server read; the island only
// formats it in the time zone of the browser and sends the member's answer.
// +gmLabels+, given only to an account that leads a table, opens the answer of
// the game master and carries the texts of the cancellation popup.
export default function PlanningIsland({ labels, gmLabels, profilePath = "/profil" }) {
  const [today] = useState(() => new Date())
  const [month, setMonth] = useState(() => monthOf(today))
  const [answers, setAnswers] = useState({})
  const [announcement, setAnnouncement] = useState("")
  const [cancelled, setCancelled] = useState([])
  const upcoming = useUpcomingSessions()
  const monthSessions = useMonthSessions(month)
  const { reload } = upcoming

  const onAnswered = useCallback(
    (sessionId, status) => {
      setAnswers((current) => ({ ...current, [sessionId]: status }))
      reload()
    },
    [reload],
  )

  // The server deleted the session: a read already on its way cannot bring it back.
  const isPlanned = (session) => !cancelled.some((gone) => gone.id === session.id)
  const lastCancelled = cancelled.at(-1)
  const notice = lastCancelled
    ? fill(gmLabels.cancelled, { party: lastCancelled.party.name, date: formatDay(lastCancelled.starts_at) })
    : ""

  return (
    <div className="planning-screen">
      <PlanningCalendar
        month={month}
        sessions={monthSessions.filter(isPlanned)}
        today={today}
        labels={labels}
        onPrevious={() => setMonth((current) => shiftMonth(current, -1))}
        onNext={() => setMonth((current) => shiftMonth(current, 1))}
      />
      <div className="planning-screen__side">
        <PlanningSessionList
          status={upcoming.status}
          sessions={upcoming.sessions.filter(isPlanned)}
          answers={answers}
          labels={labels}
          gmLabels={gmLabels}
          notice={notice}
          onAnswered={onAnswered}
          onCancelled={(session) => setCancelled((current) => [...current, session])}
          announce={setAnnouncement}
        />
        <NotifyBlock labels={labels} profilePath={profilePath} />
      </div>
      <p className="ds-visually-hidden" role="status" aria-live="polite">{announcement}</p>
    </div>
  )
}

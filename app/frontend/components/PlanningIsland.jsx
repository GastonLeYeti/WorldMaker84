import { useCallback, useState } from "react"
import { monthOf, shiftMonth } from "../lib/planningDates"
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
// formats it in the time zone of the browser and sends the player's answer.
export default function PlanningIsland({ labels, profilePath = "/profil" }) {
  const [today] = useState(() => new Date())
  const [month, setMonth] = useState(() => monthOf(today))
  const [answers, setAnswers] = useState({})
  const [announcement, setAnnouncement] = useState("")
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

  return (
    <div className="planning-screen">
      <PlanningCalendar
        month={month}
        sessions={monthSessions}
        today={today}
        labels={labels}
        onPrevious={() => setMonth((current) => shiftMonth(current, -1))}
        onNext={() => setMonth((current) => shiftMonth(current, 1))}
      />
      <div className="planning-screen__side">
        <PlanningSessionList
          status={upcoming.status}
          sessions={upcoming.sessions}
          answers={answers}
          labels={labels}
          onAnswered={onAnswered}
          announce={setAnnouncement}
        />
        <NotifyBlock labels={labels} profilePath={profilePath} />
      </div>
      <p className="ds-visually-hidden" role="status" aria-live="polite">{announcement}</p>
    </div>
  )
}

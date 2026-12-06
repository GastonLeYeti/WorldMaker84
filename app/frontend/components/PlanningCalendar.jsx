import { useMemo } from "react"
import { buildMonthWeeks, localDateKey, monthTitle, weekdayNames } from "../lib/planningDates"

// Sessions grouped by local day ("YYYY-MM-DD").
function groupByDay(sessions) {
  const days = new Map()
  sessions.forEach((session) => {
    const key = localDateKey(new Date(session.starts_at))
    days.set(key, [...(days.get(key) || []), session])
  })
  return days
}

function ChevronIcon({ direction }) {
  const path = direction === "left" ? "m14.4 6-6 6 6 6" : "m9.6 6 6 6-6 6"
  return (
    <svg className="ds-icon" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true" focusable="false">
      <path d={path} />
    </svg>
  )
}

// One session pill in a day cell: filled for a table led, tinted for a table
// played. The role is written in text (visually hidden), not only by colour.
function SessionPill({ session, labels }) {
  const role = session.role === "gm" ? labels.role_gm : labels.role_player
  return (
    <li className={`planning-cal__pill planning-cal__pill--${session.role === "gm" ? "led" : "played"}`}>
      <span className="ds-visually-hidden">{role} : </span>
      {session.party.name}
    </li>
  )
}

// A cell of the calendar (design system calendar cell): surface 2 when it
// carries a session, copper ring for today.
function DayCell({ cell, sessions, isToday, labels }) {
  if (!cell.inMonth) return <td className="planning-cal__cell planning-cal__cell--out" />
  const classes = ["planning-cal__cell", sessions.length > 0 && "planning-cal__cell--event", isToday && "planning-cal__cell--today"]
  return (
    <td className={classes.filter(Boolean).join(" ")} data-date={cell.key} aria-current={isToday ? "date" : undefined}>
      <span className="planning-cal__day">{cell.day}</span>
      {sessions.length > 0 && (
        <ul className="planning-cal__pills">
          {sessions.map((session) => (
            <SessionPill key={session.id} session={session} labels={labels} />
          ))}
        </ul>
      )}
    </td>
  )
}

function Legend({ labels }) {
  return (
    <ul className="planning-cal__legend">
      <li><span className="planning-cal__dot planning-cal__dot--led" aria-hidden="true" />{labels.role_gm}</li>
      <li><span className="planning-cal__dot planning-cal__dot--played" aria-hidden="true" />{labels.role_player}</li>
    </ul>
  )
}

// Monthly calendar of the sessions of every table. Navigation by two native buttons.
export default function PlanningCalendar({ month, sessions, today, labels, onPrevious, onNext }) {
  const weeks = useMemo(() => buildMonthWeeks(month), [month])
  const days = useMemo(() => groupByDay(sessions), [sessions])
  const weekdays = useMemo(() => weekdayNames(), [])
  const todayKey = localDateKey(today)

  return (
    <section className="ds-card planning-cal" aria-labelledby="planning-month-title">
      <div className="planning-cal__bar">
        <h2 id="planning-month-title" className="planning-cal__title">{monthTitle(month)}</h2>
        <div className="planning-cal__nav">
          <button type="button" className="ds-icon-button" aria-label={labels.previous_month} onClick={onPrevious}>
            <ChevronIcon direction="left" />
          </button>
          <button type="button" className="ds-icon-button" aria-label={labels.next_month} onClick={onNext}>
            <ChevronIcon direction="right" />
          </button>
        </div>
        <Legend labels={labels} />
      </div>
      <table className="planning-cal__grid">
        <thead>
          <tr>
            {weekdays.map((weekday) => (
              <th key={weekday.long} scope="col" className="planning-cal__weekday" abbr={weekday.long}>{weekday.short}</th>
            ))}
          </tr>
        </thead>
        <tbody>
          {weeks.map((week) => (
            <tr key={week[0].key}>
              {week.map((cell) => (
                <DayCell key={cell.key} cell={cell} sessions={days.get(cell.key) || []} isToday={cell.key === todayKey} labels={labels} />
              ))}
            </tr>
          ))}
        </tbody>
      </table>
    </section>
  )
}

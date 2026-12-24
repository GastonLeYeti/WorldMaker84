import { dateParts } from "../lib/planningDates"

// Day of a session in large figures; decorative, the date is also written out
// or read in the calendar.
export default function PlanningDateBlock({ startsAt }) {
  const date = dateParts(startsAt)
  return (
    <div className="planning-session__date" aria-hidden="true">
      <span className="planning-session__weekday">{date.weekday}</span>
      <span className="planning-session__day">{date.day}</span>
      <span className="planning-session__month">{date.month}</span>
    </div>
  )
}

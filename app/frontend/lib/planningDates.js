// Date helpers of the Planning screen. The server serves UTC instants; every
// day, hour and month shown here is read in the time zone of the browser.

const LOCALE = "fr-FR"

// "YYYY-MM-DD" of +date+ read in the local time zone.
export function localDateKey(date) {
  const month = String(date.getMonth() + 1).padStart(2, "0")
  const day = String(date.getDate()).padStart(2, "0")
  return `${date.getFullYear()}-${month}-${day}`
}

// { year, month0 } of the month that holds +date+ (local time).
export function monthOf(date) {
  return { year: date.getFullYear(), month0: date.getMonth() }
}

// Month shifted by +delta+ months; the year rolls over on its own.
export function shiftMonth({ year, month0 }, delta) {
  const shifted = new Date(year, month0 + delta, 1)
  return monthOf(shifted)
}

// "YYYY-MM" of the UTC month that holds the first instant of a local month,
// shifted by +delta+ UTC months: the keys the server read understands.
function utcMonthKey(year, month0, delta) {
  const shifted = new Date(Date.UTC(year, month0 + delta, 1))
  return `${shifted.getUTCFullYear()}-${String(shifted.getUTCMonth() + 1).padStart(2, "0")}`
}

// The UTC months to read so that every local day of the displayed month is
// covered whatever the offset of the browser: the previous, the same and the
// next UTC month.
export function monthKeysToRead({ year, month0 }) {
  return [-1, 0, 1].map((delta) => utcMonthKey(year, month0, delta))
}

// Cells of a month, weeks starting on Monday; leading and trailing cells out
// of the month have `inMonth: false`.
export function buildMonthWeeks({ year, month0 }) {
  const offset = (new Date(year, month0, 1).getDay() + 6) % 7
  const length = new Date(year, month0 + 1, 0).getDate()
  const cells = Array.from({ length: Math.ceil((offset + length) / 7) * 7 }, (_, index) => {
    const day = index - offset + 1
    const inMonth = day >= 1 && day <= length
    return { day, inMonth, key: inMonth ? localDateKey(new Date(year, month0, day)) : `out-${index}` }
  })
  return Array.from({ length: cells.length / 7 }, (_, week) => cells.slice(week * 7, week * 7 + 7))
}

// Localised title of a month: long month name and year.
export function monthTitle({ year, month0 }) {
  return new Intl.DateTimeFormat(LOCALE, { month: "long", year: "numeric" }).format(new Date(year, month0, 1))
}

// Short weekday names, Monday first.
export function weekdayNames() {
  const formatter = new Intl.DateTimeFormat(LOCALE, { weekday: "short" })
  const longFormatter = new Intl.DateTimeFormat(LOCALE, { weekday: "long" })
  return Array.from({ length: 7 }, (_, index) => {
    const date = new Date(2024, 0, 1 + index)
    return { short: formatter.format(date), long: longFormatter.format(date) }
  })
}

// Local hour of an ISO instant, e.g. "20:00".
export function formatTime(iso) {
  return new Intl.DateTimeFormat(LOCALE, { hour: "2-digit", minute: "2-digit", hour12: false }).format(new Date(iso))
}

// Local weekday, day and month of an ISO instant, for the date block of a session.
export function dateParts(iso) {
  const date = new Date(iso)
  return {
    weekday: new Intl.DateTimeFormat(LOCALE, { weekday: "short" }).format(date),
    day: date.getDate(),
    month: new Intl.DateTimeFormat(LOCALE, { month: "short" }).format(date),
  }
}

// Local day of an ISO instant written out, e.g. "samedi 14 novembre".
export function formatDay(iso) {
  return new Intl.DateTimeFormat(LOCALE, { weekday: "long", day: "numeric", month: "long" }).format(new Date(iso))
}

import { fill } from "./fill"

// Where and how long, from the server's location key and duration.
export function sessionMeta(session, labels) {
  const place = session.location === "other" ? session.location_details : labels[`location_${session.location}`]
  return [place, fill(labels.duration, { minutes: session.duration_minutes })].filter(Boolean).join(" · ")
}

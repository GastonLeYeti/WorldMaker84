// Requests of the Planning screen. The server decides: a session is read from
// GET /planning/sessions, an answer is recorded by PUT and a session cancelled
// by DELETE; nothing is validated nor computed here.

const SESSIONS_PATH = "/planning/sessions"

// Reads the CSRF token of the page. Called at each request, never cached.
function csrfToken() {
  return document.head.querySelector('meta[name="csrf-token"]')?.getAttribute("content") ?? ""
}

// Sessions of the account: the upcoming ones, or the ones of the UTC month
// +month+ ("YYYY-MM"). Resolves `{ ok, sessions }`.
export async function readSessions(month) {
  const url = month ? `${SESSIONS_PATH}?month=${month}` : SESSIONS_PATH
  try {
    const response = await fetch(url, { headers: { Accept: "application/json" }, credentials: "same-origin" })
    if (!response.ok) return { ok: false, sessions: [] }
    const data = await response.json()
    return { ok: true, sessions: Array.isArray(data.sessions) ? data.sessions : [] }
  } catch {
    return { ok: false, sessions: [] }
  }
}

// Next session of one party, answers included; null when none is to come.
// Resolves `{ ok, session }`.
export async function readNextSession(partyId) {
  try {
    const response = await fetch(`/parties/${partyId}/next_session`, { headers: { Accept: "application/json" }, credentials: "same-origin" })
    if (!response.ok) return { ok: false }
    return { ok: true, session: (await response.json()).session }
  } catch {
    return { ok: false }
  }
}

// Records the answer of the signed-in member to a session (the member is
// always the account, the server reads no member identifier). Resolves
// `{ ok, status }` where status is the one the server recorded.
export async function sendAttendance(session, status) {
  try {
    const response = await fetch(`/parties/${session.party.id}/game_sessions/${session.id}/attendance`, {
      method: "PUT",
      headers: { "X-CSRF-Token": csrfToken(), "Content-Type": "application/json", Accept: "application/json" },
      credentials: "same-origin",
      body: JSON.stringify({ attendance: { status } }),
    })
    const data = await response.json().catch(() => ({}))
    return { ok: response.ok, status: data.status }
  } catch {
    return { ok: false, status: undefined }
  }
}

// Deletes a session the signed-in account leads; the server checks the right
// and tells the players by e-mail. Resolves `{ ok }`.
export async function cancelSession(session) {
  try {
    const response = await fetch(`/parties/${session.party.id}/game_sessions/${session.id}`, {
      method: "DELETE",
      headers: { "X-CSRF-Token": csrfToken(), Accept: "application/json" },
      credentials: "same-origin",
    })
    return { ok: response.ok }
  } catch {
    return { ok: false }
  }
}

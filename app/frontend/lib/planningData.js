import { useCallback, useEffect, useMemo, useState } from "react"
import { monthKeysToRead } from "./planningDates"
import { readSessions } from "./planningRequests"

// Upcoming sessions of the account, loaded once; `reload` reads them again
// (after an answer, so that the counts and the detail come from the server).
export function useUpcomingSessions() {
  const [state, setState] = useState({ status: "loading", sessions: [] })

  const reload = useCallback(async () => {
    const result = await readSessions()
    setState((current) => (result.ok ? { status: "ready", sessions: result.sessions } : { ...current, status: "error" }))
  }, [])

  useEffect(() => {
    let cancelled = false
    readSessions().then((result) => {
      if (!cancelled) setState(result.ok ? { status: "ready", sessions: result.sessions } : { status: "error", sessions: [] })
    })
    return () => {
      cancelled = true
    }
  }, [])

  return { ...state, reload }
}

// Sessions around the displayed month, keyed by UTC month: the previous, the
// same and the next UTC month are read so that every local day is covered.
// Resolves to a flat, de-duplicated list.
export function useMonthSessions(month) {
  const [byKey, setByKey] = useState({})
  const keys = useMemo(() => monthKeysToRead(month), [month])

  useEffect(() => {
    let cancelled = false
    keys.forEach(async (key) => {
      const result = await readSessions(key)
      if (!cancelled && result.ok) setByKey((current) => ({ ...current, [key]: result.sessions }))
    })
    return () => {
      cancelled = true
    }
  }, [keys])

  return useMemo(() => {
    const unique = new Map()
    keys.forEach((key) => (byKey[key] || []).forEach((session) => unique.set(session.id, session)))
    return [...unique.values()]
  }, [byKey, keys])
}

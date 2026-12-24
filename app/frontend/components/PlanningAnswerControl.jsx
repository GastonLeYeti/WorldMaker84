import { useRef, useState } from "react"
import { cancelSession, sendAttendance } from "../lib/planningRequests"
import PlanningCancelPopup from "./PlanningCancelPopup"
import Segmented from "./Segmented"

const ANSWERS = ["present", "maybe", "absent"]

// The three answers of a member to a session, for himself only. The chosen one
// is announced by aria-pressed; the confirmation goes to a polite live region
// of the page (`announce`). With +gmLabels+ (a session the member leads),
// "absent" is not recorded at once: a popup first offers to cancel the session.
export default function PlanningAnswerControl({ session, current, labels, gmLabels, onAnswered, onCancelled, announce }) {
  const groupRef = useRef(null)
  const [busy, setBusy] = useState(false)
  const [asking, setAsking] = useState(false)
  const options = ANSWERS.map((status) => [status, labels[`answer_${status}`]])
  const headingId = `planning-answer-${session.id}`

  // Resolves with the error text, or null once the server recorded the answer.
  const record = async (status) => {
    setBusy(true)
    const result = await sendAttendance(session, status)
    setBusy(false)
    if (!result.ok) return labels.answer_error
    onAnswered(session.id, result.status || status)
    announce(labels.answer_saved)
    return null
  }

  const choose = async (status) => {
    if (busy) return
    if (gmLabels && status === "absent") return setAsking(true)
    const failure = await record(status)
    if (failure) announce(failure)
  }

  // Safari does not focus a clicked button: the focus is given back explicitly.
  const closePopup = () => {
    setAsking(false)
    groupRef.current?.querySelectorAll("button")[ANSWERS.indexOf("absent")]?.focus()
  }

  const keep = async () => {
    const failure = await record("absent")
    if (!failure) closePopup()
    return failure
  }

  const cancel = async () => {
    const { ok } = await cancelSession(session)
    if (!ok) return gmLabels.cancel_error
    onCancelled(session)
    return null
  }

  return (
    <div className="planning-session__answer">
      <span id={headingId} className="ds-visually-hidden">{labels.answers_group}</span>
      <div ref={groupRef}>
        <Segmented labelledBy={headingId} options={options} value={current} onChange={choose} />
      </div>
      {asking && <PlanningCancelPopup session={session} labels={gmLabels} onKeep={keep} onCancelSession={cancel} onDismiss={closePopup} />}
    </div>
  )
}

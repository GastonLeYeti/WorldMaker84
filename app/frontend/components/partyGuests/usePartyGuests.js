import { useRef, useState } from "react"
import { fill } from "../../lib/fill"
import { refusalMessage } from "../../lib/partyGuestRequests"

const without = (people, readableId) => people.filter((person) => person.readable_id !== readableId)

// State of the people of the block (prepared list, pending invitations) and
// the requests that change it. The lists only change after the server agreed.
// `onLeave(section)` is called when a row leaves a section with its buttons.
export function usePartyGuests({ prepared: initialPrepared, pending: initialPending, labels, requests, onLeave }) {
  const [prepared, setPrepared] = useState(initialPrepared)
  const [pending, setPending] = useState(initialPending)
  const [feedback, setFeedback] = useState({}) // { prepared | pending: { notice, failure } }
  const busy = useRef(false)

  // One request at a time: a second click meanwhile is ignored (undefined).
  const once = async (request) => {
    if (busy.current) return undefined
    busy.current = true
    setFeedback({})
    try {
      return await request()
    } finally {
      busy.current = false
    }
  }

  const refuse = (section, { pseudo }, result) =>
    setFeedback({ [section]: { failure: fill(labels.refusal, { pseudo, reason: refusalMessage(result, labels) }) } })

  const invited = (invitation) => {
    setPrepared((people) => without(people, invitation.readable_id))
    setPending((people) => [...without(people, invitation.readable_id), invitation])
    setFeedback({ pending: { notice: fill(labels.invited, invitation) } })
  }

  // Resolves the message of the refusal, null on success, undefined if ignored.
  const inviteTyped = async (readableId) => {
    const result = await once(() => requests.invite(readableId))
    if (!result) return undefined
    if (!result.ok) return refusalMessage(result, labels)
    invited(result.data.invitation)
    return null
  }

  const invitePrepared = async (person) => {
    const result = await once(() => requests.invite(person.readable_id))
    if (!result) return
    if (!result.ok) return refuse("prepared", person, result)
    invited(result.data.invitation)
    onLeave("prepared")
  }

  const removePrepared = async (person) => {
    const result = await once(() => requests.removePrepared(person.readable_id))
    if (!result) return
    if (!result.ok) return refuse("prepared", person, result)
    setPrepared((people) => without(people, person.readable_id))
    setFeedback({ prepared: { notice: fill(labels.removed, person) } })
    onLeave("prepared")
  }

  // Refused as no longer pending (422) or unknown (404): the row is out of
  // date, it leaves the list too.
  const revoke = async (invitation) => {
    const result = await once(() => requests.revoke(invitation.id))
    if (!result) return
    if (result.ok) setFeedback({ pending: { notice: fill(labels.revoked, invitation) } })
    else refuse("pending", invitation, result)
    if (!result.ok && ![404, 422].includes(result.status)) return
    setPending((people) => without(people, invitation.readable_id))
    onLeave("pending")
  }

  return { prepared, pending, feedback, inviteTyped, invitePrepared, removePrepared, revoke }
}

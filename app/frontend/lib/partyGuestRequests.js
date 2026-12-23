// Requests of the « Joueurs et invitations » block. The server decides; each
// call resolves `{ ok, status, data }` and never rejects (see sendJson).
import { sendJson } from "./combatRequests"

export function partyGuestRequests(partyId) {
  const base = `/parties/${partyId}`
  return {
    invite: (readableId) => sendJson("POST", `${base}/invitations`, { party_invitation: { readable_id: readableId } }),
    revoke: (invitationId) => sendJson("DELETE", `${base}/invitations/${invitationId}`),
    removePrepared: (readableId) => sendJson("DELETE", `${base}/prepared_invitees`, { readable_id: readableId }),
    readCode: () => sendJson("GET", `${base}/code`),
    issueCode: () => sendJson("POST", `${base}/code`),
    revokeCode: () => sendJson("DELETE", `${base}/code`),
  }
}

// Message of a refusal: the one the server wrote, else the matching label.
export function refusalMessage({ status, data }, labels) {
  if (data?.error) return data.error
  return status === 429 ? labels.rate_limited : labels.failed
}

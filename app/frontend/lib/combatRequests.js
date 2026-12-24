// Requests of the combat screens. Every mutation goes over HTTP with the CSRF
// token of the page and the session cookie; the server decides and answers
// with its own projection. Nothing is validated nor computed here.

// Reads the CSRF token of the page. Called at each request, never cached.
function csrfToken() {
  return document.head.querySelector('meta[name="csrf-token"]')?.getAttribute("content") ?? ""
}

// Sends +body+ as JSON with +method+ to +url+. Resolves `{ ok, status, data,
// reason }`: `reason` joins the messages of a refusal ("" when the server gave
// none); a network failure gives `status: 0`.
export async function sendJson(method, url, body) {
  try {
    const response = await fetch(url, {
      method,
      headers: { "X-CSRF-Token": csrfToken(), "Content-Type": "application/json", Accept: "application/json" },
      credentials: "same-origin",
      body: body === undefined ? undefined : JSON.stringify(body),
    })
    const data = response.status === 204 ? {} : await response.json().catch(() => ({}))
    const reason = Array.isArray(data?.errors) ? data.errors.join(" ") : ""
    return { ok: response.ok, status: response.status, data, reason }
  } catch {
    return { ok: false, status: 0, data: {}, reason: "" }
  }
}

// Addresses of the combat routes of party +partyId+.
export function combatUrls(partyId) {
  const base = `/parties/${partyId}`
  return {
    combat: `${base}/combat`,
    nextTurn: `${base}/combat/next_turn`,
    placement: `${base}/combat/placement`,
    reachableCells: `${base}/combat/reachable_cells`,
    weapons: `${base}/combat/weapons`,
    targeting: (weaponId) => `${base}/combat/targeting?armory_id=${weaponId}`,
    area: (weaponId, place) => `${base}/combat/area?${new URLSearchParams({ armory_id: weaponId, ...place })}`,
    aim: `${base}/combat/aim`,
    order: `${base}/combat/order`,
    participants: `${base}/combat/participants`,
    participant: (id) => `${base}/combat/participants/${id}`,
    characterHitPoints: (id) => `${base}/characters/${id}/hit_points`,
    creatureTokens: `${base}/creature_tokens`,
    creatureToken: (id) => `${base}/creature_tokens/${id}`,
    creatureHitPoints: (id) => `${base}/creature_tokens/${id}/hit_points`,
  }
}

// Ids of the participants after moving +id+ one place "earlier" or "later";
// the server only accepts a swap inside a tie.
export function reorderedIds(participants, id, direction) {
  const ids = participants.map((participant) => participant.id)
  const index = ids.indexOf(id)
  const other = direction === "earlier" ? index - 1 : index + 1
  if (index < 0 || other < 0 || other >= ids.length) return ids
  ;[ids[index], ids[other]] = [ids[other], ids[index]]
  return ids
}

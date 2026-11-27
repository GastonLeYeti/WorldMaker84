// Reads the CSRF token of the page. Called at each request, never cached or
// stored: the meta tag is the only place where the token lives.
function csrfToken() {
  return document.head.querySelector('meta[name="csrf-token"]')?.getAttribute("content") ?? ""
}

// Reads the reasons of a refused move, "" when the answer carries none.
async function refusalReason(response) {
  try {
    const body = await response.json()
    return Array.isArray(body?.errors) ? body.errors.join(" ") : ""
  } catch {
    return ""
  }
}

// Asks the server to move pawn +tokenId+ of party +partyId+ to cell (x, y), by
// HTTP (CSRF + server-side authorization). The server decides: resolves
// `{ ok: true, move }` with the move message, or `{ ok: false, reason }`
// where reason is "" when the server gave none (caller shows a generic text).
export async function requestMove(partyId, tokenId, x, y) {
  try {
    const response = await fetch(`/parties/${partyId}/token_positions/${tokenId}`, {
      method: "PATCH",
      headers: {
        "X-CSRF-Token": csrfToken(),
        "Content-Type": "application/json",
        Accept: "application/json",
      },
      credentials: "same-origin",
      body: JSON.stringify({ x, y }),
    })
    if (!response.ok) return { ok: false, reason: await refusalReason(response) }
    return { ok: true, move: await response.json() }
  } catch {
    return { ok: false, reason: "" }
  }
}

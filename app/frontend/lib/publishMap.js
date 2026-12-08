// Reads the CSRF token of the page at each call, never cached.
function csrfToken() {
  return document.head.querySelector('meta[name="csrf-token"]')?.getAttribute("content") ?? ""
}

// Asks the server to publish the map of party +partyId+ to the players, by
// HTTP (CSRF + server-side authorization). The server decides and answers 2xx
// again when the map is already published. Resolves true when accepted.
export async function requestPublication(partyId) {
  try {
    const response = await fetch(`/parties/${partyId}/map/publish`, {
      method: "POST",
      headers: { "X-CSRF-Token": csrfToken(), Accept: "application/json" },
      credentials: "same-origin",
    })
    return response.ok
  } catch {
    return false
  }
}

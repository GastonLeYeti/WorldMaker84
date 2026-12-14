// Reads the CSRF token of the page at each call, never cached.
function csrfToken() {
  return document.head.querySelector('meta[name="csrf-token"]')?.getAttribute("content") ?? ""
}

// Sends one JSON PATCH to the server, which decides. Resolves the parsed body
// of the answer when accepted, null when refused or unreachable.
async function patchJson(path, payload) {
  try {
    const response = await fetch(path, {
      method: "PATCH",
      headers: { "X-CSRF-Token": csrfToken(), "Content-Type": "application/json", Accept: "application/json" },
      credentials: "same-origin",
      body: JSON.stringify(payload),
    })
    return response.ok ? await response.json() : null
  } catch {
    return null
  }
}

// Switches the memory of the fog of party +partyId+; resolves { fog_memory } or null.
export const requestFogMemory = (partyId, value) => patchJson(`/parties/${partyId}/map/fog_memory`, { fog_memory: value })

// Sets the manual vision adjustment of a character; resolves { vision } or null.
export const requestVisionAdjustment = (partyId, characterId, value) =>
  patchJson(`/parties/${partyId}/characters/${characterId}/vision_adjustment`, { vision_adjustment: value })

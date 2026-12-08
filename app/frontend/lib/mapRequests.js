// Reads the CSRF token of the page. Called at each request, never cached.
function csrfToken() {
  return document.head.querySelector('meta[name="csrf-token"]')?.getAttribute("content") ?? ""
}

// POSTs +body+ as JSON (CSRF + same-origin session). Resolves
// `{ ok, status, data }`; a network failure or an unreadable answer gives
// `status: 0` / `data: {}`. The server decides: nothing is validated here.
export async function postJson(url, body) {
  try {
    const response = await fetch(url, {
      method: "POST",
      headers: {
        "X-CSRF-Token": csrfToken(),
        "Content-Type": "application/json",
        Accept: "application/json",
      },
      credentials: "same-origin",
      body: JSON.stringify(body),
    })
    const data = await response.json().catch(() => ({}))
    return { ok: response.ok, status: response.status, data }
  } catch {
    return { ok: false, status: 0, data: {} }
  }
}

// Splits the 422/409 body of the server: messages by field (`field_errors`)
// and the messages that name no field (what is left of `errors`).
export function readErrors(data) {
  const fields = data?.field_errors && typeof data.field_errors === "object" ? data.field_errors : {}
  const named = new Set(Object.values(fields).flat())
  const general = (Array.isArray(data?.errors) ? data.errors : []).filter((message) => !named.has(message))
  return { fields, general }
}

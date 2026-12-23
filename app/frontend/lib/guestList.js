// Pure rules of the guest list prepared at the step « Joueurs » of the creation
// of a party. They only spare a useless request and explain a refusal at once:
// the server checks the whole list again when the party is created.

const READABLE_ID = /^#[A-Z]{3}-\d{4}$/

// The identifier as the server stores it: capitals, a leading « # » and a
// plain hyphen, whatever was typed or pasted.
export function normalizeReadableId(text) {
  const compact = text.replace(/\s/g, "").replace(/[‐-―]/g, "-").toUpperCase()
  if (compact === "") return ""
  return compact.startsWith("#") ? compact : `#${compact}`
}

// Key of the message refusing `readableId`, or null when it can be looked up.
export function refusalOf(readableId, { listed, own, max }) {
  if (listed.length >= max) return "full"
  if (readableId === "") return "blank"
  if (!READABLE_ID.test(readableId)) return "format"
  if (readableId === own) return "self"
  if (listed.includes(readableId)) return "duplicate"
  return null
}

// `href` (a path of the screen) carrying exactly the guests `listed`.
export function pathWithGuests(href, listed) {
  const url = new URL(href, "http://localhost")
  url.searchParams.delete("invitee_ids[]")
  listed.forEach((readableId) => url.searchParams.append("invitee_ids[]", readableId))
  return url.pathname + url.search
}

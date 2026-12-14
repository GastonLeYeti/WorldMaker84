import { SIDES, presentTypes, throwLayout } from "../components/dice/diceRules"
import { normalizeStyle } from "../components/dice/diceStyle"

// Reads the CSRF token of the page at each call; it is never kept.
const csrfToken = () => document.head.querySelector('meta[name="csrf-token"]')?.getAttribute("content") ?? ""

const jsonHeaders = () => ({ "X-CSRF-Token": csrfToken(), "Content-Type": "application/json", Accept: "application/json" })

// Body of a virtual roll: the composition and the advantage only, never a
// result (the server draws the dice).
export function virtualBody({ counts, mode, advType, modifier }) {
  const body = {
    composition: presentTypes(counts).map((type) => ({ sides: SIDES[type], count: counts[type] })),
    modifier,
    advantage: mode === "normal" ? "none" : mode,
  }
  if (mode !== "normal") body.advantage_sides = SIDES[advType]
  return body
}

// Body of a physical entry: the values are the ones the player typed, one per
// die, in the order of the formula.
export function physicalBody({ counts, advType, modifier, values }) {
  const { types } = throwLayout(counts, "normal", advType)
  return { dice: types.map((type, i) => ({ sides: SIDES[type], value: values[i] })), modifier }
}

// Seed of the animation only: derived from the id of the roll, it decides
// nothing (the values come from the server and are imposed on the faces).
const animationSeed = (id) => Math.imul(Number(id) || 1, 2654435761) >>> 0

// A roll event of the server (DiceRollProjection) in the shape of the dice
// components. +author_dice_style+ paints the dice when the server sends it.
export function toResult(event) {
  const style = normalizeStyle(event.author_dice_style ?? {})
  return {
    id: event.id,
    seed: animationSeed(event.id),
    who: event.author,
    kind: event.mode,
    dice: event.dice.map((die) => ({ type: `d${die.sides}`, value: die.value, dropped: !die.kept, ...style })),
    modifier: event.modifier,
    critical: event.critical,
    mode: event.advantage === "none" ? "normal" : event.advantage,
    advType: event.advantage_sides ? `d${event.advantage_sides}` : "d20",
    total: event.total,
  }
}

// An entry of the history list for a roll event.
export function toEntry(event) {
  const result = toResult(event)
  return { id: result.id, who: result.who, kind: result.kind, result }
}

// Reads the first message of a refusal `{ errors: [String] }`, "" without one.
async function refusal(response) {
  try {
    const body = await response.json()
    return Array.isArray(body?.errors) ? String(body.errors[0] ?? "") : ""
  } catch {
    return ""
  }
}

// Asks the server for a roll. Resolves with the result in the shape of the
// dice components, or rejects with an Error (`refusal: true`) carrying the server's message.
export async function requestRoll(partyId, request) {
  const physical = request.kind === "physical"
  const response = await fetch(`/parties/${partyId}/${physical ? "physical_dice_rolls" : "dice_rolls"}`, {
    method: "POST",
    headers: jsonHeaders(),
    credentials: "same-origin",
    body: JSON.stringify(physical ? physicalBody(request) : virtualBody(request)),
  })
  if (!response.ok) throw Object.assign(new Error(await refusal(response)), { refusal: true })
  return toResult(await response.json())
}

// The latest rolls of the party, oldest first; an empty list when unreadable.
export async function fetchHistory(partyId) {
  try {
    const response = await fetch(`/parties/${partyId}/dice_rolls`, { headers: { Accept: "application/json" }, credentials: "same-origin" })
    return response.ok ? await response.json() : []
  } catch {
    return []
  }
}

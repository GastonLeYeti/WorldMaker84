// Interface-side rules of the dice popup: what the controls allow and how the
// composition reads. The server decides every roll (values, kept dice, total,
// critical, verdict); nothing here computes an outcome.
export const DICE_TYPES = ["d4", "d6", "d8", "d10", "d12", "d20"]
export const MAX_DICE = 10
export const MODES = ["normal", "advantage", "disadvantage"]
export const SIDES = { d4: 4, d6: 6, d8: 8, d10: 10, d12: 12, d20: 20 }

// Number of dice of a composition ({ d20: 1, d6: 2 }).
export const compositionSize = (counts) => DICE_TYPES.reduce((sum, type) => sum + (counts[type] || 0), 0)

// Types present in a composition, the biggest die first.
export const presentTypes = (counts) => [...DICE_TYPES].reverse().filter((type) => (counts[type] || 0) > 0)

// Dice that really roll: under advantage or disadvantage, one die of the chosen
// type rolls twice, and the second roll counts in the ceiling of 10.
export function physicalSize(counts, mode, advType) {
  const twin = mode !== "normal" && (counts[advType] || 0) > 0
  return compositionSize(counts) + (twin ? 1 : 0)
}

// True when one more die of +type+ still fits under the ceiling.
export const canAddDie = (counts, type, mode, advType) => (
  physicalSize({ ...counts, [type]: (counts[type] || 0) + 1 }, mode, advType) <= MAX_DICE
)

// True when the second roll of advantage or disadvantage still fits.
export const canUseAdvantage = (counts) => compositionSize(counts) > 0 && compositionSize(counts) < MAX_DICE

// Type the advantage applies to: the chosen one when it is present, else the
// biggest die of the composition (null when there is no die).
export function resolveAdvType(counts, advType) {
  if ((counts[advType] || 0) > 0) return advType
  return presentTypes(counts)[0] ?? null
}

// Mode that stays valid for a composition: no dice or no room, back to normal.
export function resolveMode(counts, mode) {
  return mode !== "normal" && !canUseAdvantage(counts) ? "normal" : mode
}

// Dice that physically roll, in formula order: the biggest die first, and the
// twin of the chosen type right after its first die. Returns the types and the
// index pair of the twins (null in normal mode).
export function throwLayout(counts, mode, advType) {
  const types = []
  let pair = null
  presentTypes(counts).forEach((type) => {
    for (let k = 0; k < counts[type]; k++) {
      types.push(type)
      if (mode !== "normal" && type === advType && k === 0) {
        pair = [types.length - 1, types.length]
        types.push(type)
      }
    }
  })
  return { types, pair }
}

// Signed text of a number: "+2", "−1" (true minus sign), "+0".
export const signed = (n) => `${n < 0 ? "−" : "+"}${Math.abs(n)}`

// Formula of a composition: "1d20 + 2d6 +2".
export function formulaText(counts, modifier = 0) {
  const parts = presentTypes(counts).map((type) => `${counts[type]}${type}`)
  const tail = modifier ? [`${modifier < 0 ? "−" : "+"} ${Math.abs(modifier)}`] : []
  const joined = [parts.join(" + "), ...tail].filter(Boolean).join(" ")
  return parts.length || !modifier ? joined : signed(modifier)
}

// Validates the typed results of a physical roll against the dice thrown (one
// value per die, in order). Returns { values } or { error: { code, ...detail } }.
export function parsePhysicalValues(text, types) {
  if (types.length > MAX_DICE) return { error: { code: "too_many", max: MAX_DICE } }
  const raw = String(text).split(/[\s,;]+/).filter(Boolean)
  if (raw.length > MAX_DICE) return { error: { code: "too_many", max: MAX_DICE } }
  if (raw.length !== types.length) return { error: { code: "count", expected: types.length } }
  const values = raw.map(Number)
  const bad = values.findIndex((v, i) => !Number.isInteger(v) || v < 1 || v > SIDES[types[i]])
  if (bad >= 0) return { error: { code: "range", position: bad + 1, type: types[bad], max: SIDES[types[bad]] } }
  return { values }
}

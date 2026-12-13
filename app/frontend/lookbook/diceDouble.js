import { SIDES, throwLayout } from "../components/dice/diceRules"
import { mulberry32 } from "../components/dice/vec"

// Offline double of the server for the dice previews: answers a roll request
// with values from a seeded generator, the kept die of an advantage pair, the
// natural critical of the kept d20 and, when the target's Defense is given,
// the verdict. Only the previews use it; the real server decides.
let counter = 0

// The response of the double to +request+ ({ kind, counts, mode, advType, modifier, values? }).
export function rollDouble(request, { who = "Maëlle", style = { color: "accent", finish: "mat" }, defense = null } = {}) {
  counter += 1
  const seed = 1000 + counter * 7919
  const R = mulberry32(seed)
  const { types, pair } = throwLayout(request.counts, request.mode, request.advType)
  const values = request.values ?? types.map((type) => 1 + Math.floor(R() * SIDES[type]))
  const dropped = new Set()
  if (pair) {
    const [i, j] = pair
    const keepFirst = request.mode === "advantage" ? values[i] >= values[j] : values[i] <= values[j]
    dropped.add(keepFirst ? j : i)
  }
  const dice = types.map((type, i) => ({ type, value: values[i], dropped: dropped.has(i), ...style }))
  const total = dice.reduce((sum, d) => sum + (d.dropped ? 0 : d.value), 0) + request.modifier
  const kept = dice.find((d) => d.type === "d20" && !d.dropped)
  const critical = kept && kept.value === 20 ? "success" : kept && kept.value === 1 ? "failure" : null
  return {
    id: `double-${counter}`, seed, who, dice, modifier: request.modifier, total, critical,
    mode: request.mode, advType: request.advType,
    ...(defense != null ? { defense, verdict: total >= defense ? "hit" : "miss" } : {}),
  }
}

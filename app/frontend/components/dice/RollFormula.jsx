import { Fragment } from "react"

// Dice of a result grouped by type, in order of appearance: the dice that do
// not count are kept in their group, struck out when displayed.
export function groupDice(dice) {
  const groups = []
  dice.forEach((die) => {
    let group = groups.find((g) => g.type === die.type)
    if (!group) { group = { type: die.type, dice: [] }; groups.push(group) }
    group.dice.push(die)
  })
  return groups
}

// Number of dice that count in a group ("1d20" whatever the twin).
const countOf = (group) => group.dice.filter((die) => !die.dropped).length

// "+ 2" or "− 1" of a modifier, empty at zero.
const modifierText = (modifier) => (modifier ? `${modifier < 0 ? "−" : "+"} ${Math.abs(modifier)}` : "")

// Formula of a result as plain text: "1d20 (17, 6 écarté) + 2d6 (4, 2) + 2".
export function formulaPlain(result, labels) {
  const parts = groupDice(result.dice).map((group) => {
    const values = group.dice.map((die) => (die.dropped ? `${die.value} ${labels.readout.discarded}` : String(die.value)))
    return `${countOf(group)}${group.type} (${values.join(", ")})`
  })
  return [parts.join(" + "), modifierText(result.modifier)].filter(Boolean).join(" ")
}

// Formula of a result: 1d20 (17, ~~6~~) + 2d6 (4, 2) + 2. A die that does not
// count is struck out and named "écarté" for screen readers.
export default function RollFormula({ result, labels }) {
  const groups = groupDice(result.dice)
  return (
    <span className="dice-formula">
      {groups.map((group, g) => (
        <Fragment key={group.type}>
          {g > 0 && " + "}
          {countOf(group)}{group.type} (
          {group.dice.map((die, i) => (
            <Fragment key={`${die.type}-${i}`}>
              {i > 0 && ", "}
              {die.dropped ? (
                <s className="dice-formula__dropped">
                  {die.value}
                  <span className="ds-visually-hidden"> {labels.readout.discarded}</span>
                </s>
              ) : (
                die.value
              )}
            </Fragment>
          ))}
          )
        </Fragment>
      ))}
      {result.modifier ? ` ${modifierText(result.modifier)}` : ""}
    </span>
  )
}


import { DICE_TYPES, MAX_DICE, canAddDie, compositionSize, formulaText, physicalSize } from "./diceRules"
import { fill } from "../../lib/fill"

// Counters d4 to d20 of a mixed roll. The ceiling of 10 dice is a rule of the
// game (the server refuses more); the counters only stop at it. The second roll
// of an advantage or disadvantage counts in the ceiling.
export default function DiceComposer({ counts, onChange, mode = "normal", advType = "d20", modifier = 0, labels }) {
  const text = labels.composer
  const size = physicalSize(counts, mode, advType)
  const step = (type, delta) => onChange({ ...counts, [type]: Math.max(0, (counts[type] || 0) + delta) })
  const formula = formulaText(counts, modifier)
  return (
    <section className="dice-composer" aria-labelledby="dice-composer-title">
      <h3 id="dice-composer-title" className="dice-section-title">{text.title}</h3>
      <ul className="dice-composer__list" aria-label={text.group}>
        {DICE_TYPES.map((type) => (
          <li key={type} className="dice-composer__item">
            <span className="dice-composer__type">{type}</span>
            <button type="button" className="ds-icon-button dice-composer__step" aria-label={fill(text.decrease, { type })} disabled={!(counts[type] > 0)} onClick={() => step(type, -1)}>
              <span aria-hidden="true">−</span>
            </button>
            <span className="dice-composer__count">{counts[type] || 0}</span>
            <button type="button" className="ds-icon-button dice-composer__step" aria-label={fill(text.increase, { type })} disabled={!canAddDie(counts, type, mode, advType)} onClick={() => step(type, 1)}>
              <span aria-hidden="true">+</span>
            </button>
          </li>
        ))}
      </ul>
      <p className="dice-composer__formula" role="status">
        {compositionSize(counts) === 0 ? text.empty : fill(text.formula, { formula })}
      </p>
      <p className={`dice-composer__count-note${size >= MAX_DICE ? " dice-composer__count-note--full" : ""}`}>
        {fill(text.count, { count: size, max: MAX_DICE })}
        {size >= MAX_DICE ? ` ${text.full}` : ""}
      </p>
    </section>
  )
}

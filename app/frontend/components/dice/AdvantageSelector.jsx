import { useId } from "react"
import { fill } from "../../lib/fill"
import Segmented from "../Segmented"
import { DICE_TYPES, MODES, canUseAdvantage, compositionSize, resolveAdvType } from "./diceRules"

// Normal, advantage or disadvantage, and the die type it applies to: one die of
// that type rolls twice, the best (advantage) or the worst (disadvantage)
// counts, the other dice do not change. The "Appliquer à" choice is hidden in
// normal mode and its types without a die are disabled. The server rolls.
export default function AdvantageSelector({ counts, mode, advType, onChange, labels }) {
  const text = labels.advantage
  const modeId = useId()
  const typeId = useId()
  const helpId = useId()
  const hasDice = compositionSize(counts) > 0
  const fits = canUseAdvantage(counts)
  const target = resolveAdvType(counts, advType)
  const disabledModes = fits ? [] : ["advantage", "disadvantage"]
  const absent = DICE_TYPES.filter((type) => !(counts[type] > 0))
  const help = mode === "normal" ? (fits ? null : hasDice ? text.no_room : text.no_dice) : fill(text[`help_${mode}`], { type: target })
  return (
    <section className="dice-advantage">
      <span id={modeId} className="ds-field__label">{text.group}</span>
      <Segmented
        labelledBy={modeId}
        describedBy={help ? helpId : undefined}
        options={MODES.map((value) => [value, text[value]])}
        value={mode}
        disabledValues={disabledModes}
        onChange={(value) => onChange({ mode: value, advType: target ?? advType })}
      />
      {mode !== "normal" && (
        <div className="dice-advantage__type">
          <span id={typeId} className="ds-field__label">{text.applies_to}</span>
          <Segmented
            labelledBy={typeId}
            options={DICE_TYPES.map((type) => [type, type])}
            value={target ?? advType}
            disabledValues={absent}
            onChange={(value) => onChange({ mode, advType: value })}
          />
        </div>
      )}
      {help && <p id={helpId} className="ds-field__hint dice-advantage__help">{help}</p>}
    </section>
  )
}

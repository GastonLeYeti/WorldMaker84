import { useId, useState } from "react"
import HpMeter from "./HpMeter"

// Damage or healing applied by the game master: an amount and two buttons.
// The current hit points and the state shown are the server's; the amount is
// sent as typed and the server bounds the result to 0..max.
//   hitPoints: { current, max, state } or null when not known yet
//   onApply("damage" | "heal", amount) resolves true when the server accepted
export default function HitPointControl({ name, hitPoints, labels, hpLabels, onApply }) {
  const amountId = useId()
  const [amount, setAmount] = useState("")
  const [busy, setBusy] = useState(false)

  const apply = async (change) => {
    setBusy(true)
    const accepted = await onApply(change, amount)
    setBusy(false)
    if (accepted) setAmount("")
  }

  return (
    <div className="hit-point-control">
      <span className="map-hud__label">{labels.hit_points_title}</span>
      {hitPoints && <HpMeter current={hitPoints.current} max={hitPoints.max} state={hitPoints.state} labels={hpLabels} />}
      <div className="hit-point-control__row">
        <label htmlFor={amountId} className="hit-point-control__label">
          {labels.amount}
        </label>
        <input
          id={amountId}
          className="ds-field__input hit-point-control__amount"
          type="number"
          inputMode="numeric"
          min="1"
          step="1"
          value={amount}
          onChange={(event) => setAmount(event.target.value)}
        />
        <button type="button" className="ds-button ds-button--secondary" disabled={busy || amount === ""} onClick={() => apply("damage")} aria-label={`${labels.damage} — ${name}`}>
          {labels.damage}
        </button>
        <button type="button" className="ds-button ds-button--secondary" disabled={busy || amount === ""} onClick={() => apply("heal")} aria-label={`${labels.heal} — ${name}`}>
          {labels.heal}
        </button>
      </div>
    </div>
  )
}

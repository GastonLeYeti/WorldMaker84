import { fill } from "../../lib/fill"
import RollFormula, { formulaPlain } from "./RollFormula"

// Result of a roll, as the server decided it: total, formula with the die that
// does not count struck out, natural critical (on the kept d20) written in full,
// and the hit or miss verdict only when the target's Defense is supplied.
// Nothing is computed here.
export default function RollReadout({ result, labels, size = "default" }) {
  const text = labels.readout
  if (!result) return <p className="dice-readout dice-readout--empty ds-field__hint">{text.empty}</p>
  const critical = result.critical ? text[`critical_${result.critical}`] : null
  const verdict = result.defense != null && result.verdict ? text[result.verdict] : null
  return (
    <section className={`dice-readout dice-readout--${size}`} aria-labelledby="dice-readout-title">
      <h3 id="dice-readout-title" className="dice-section-title">{text.title}</h3>
      <div role="status" className="dice-readout__live">
        <p className="dice-readout__total">
          <span className="dice-readout__label">{text.total}</span>
          <strong className="dice-readout__figure">{result.total}</strong>
        </p>
        <p className="dice-readout__formula">
          <RollFormula result={result} labels={labels} />
          <span className="ds-visually-hidden">{fill(text.summary, { total: result.total, formula: formulaPlain(result, labels) })}</span>
        </p>
        <p className="dice-readout__badges">
          {result.mode && result.mode !== "normal" && (
            <span className="ds-chip">{text[result.mode]} · {result.advType}</span>
          )}
          {critical && (
            <span className={`ds-chip ${result.critical === "success" ? "ds-chip--success" : "ds-chip--danger"} dice-readout__critical`}>{critical}</span>
          )}
          {verdict && (
            <span className={`ds-chip ${result.verdict === "hit" ? "ds-chip--success" : "ds-chip--warning"} dice-readout__verdict`}>
              {verdict} · {fill(text.against_defense, { defense: result.defense })}
            </span>
          )}
        </p>
      </div>
    </section>
  )
}

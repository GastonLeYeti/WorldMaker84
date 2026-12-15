import { fill } from "../../lib/fill"
import RollFormula from "./RollFormula"

// Hit or miss written after the total, only when the server gave the Defense
// of the target and its verdict (the TV never receives them).
function Verdict({ result, text }) {
  if (result.defense == null || !result.verdict) return null
  return (
    <span className={`ds-chip ${result.verdict === "hit" ? "ds-chip--success" : "ds-chip--warning"} dice-history__verdict`}>
      {text.readout[result.verdict]} · {fill(text.readout.against_defense, { defense: result.defense })}
    </span>
  )
}

// History of the rolls of the party: who, what, formula, total. The same list
// serves the popup and, in large print (size="tv"), the TV screen.
// +showVerdict+: a row also carries the verdict of its attack (game master and
// player screens); off by default.
export default function RollHistory({ entries, labels, size = "default", headingLevel = 3, showVerdict = false }) {
  const text = labels.history
  const Heading = `h${headingLevel}`
  return (
    <section className={`dice-history dice-history--${size}`} aria-labelledby="dice-history-title">
      <Heading id="dice-history-title" className="dice-section-title">{text.title}</Heading>
      {entries.length === 0 ? (
        <p className="ds-field__hint dice-history__empty">{text.empty}</p>
      ) : (
        <ol className="dice-history__list">
          {entries.map((entry) => (
            <li key={entry.id} className="dice-history__row">
              <span className="dice-history__who">{entry.who}</span>
              <span className="dice-history__what">
                <span className="dice-history__kind">{text[entry.kind]}</span>
                <RollFormula result={entry.result} labels={labels} />
              </span>
              <strong className="dice-history__total">{entry.result.total}</strong>
              {showVerdict && <Verdict result={entry.result} text={labels} />}
            </li>
          ))}
        </ol>
      )}
    </section>
  )
}

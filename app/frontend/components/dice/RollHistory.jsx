import RollFormula from "./RollFormula"

// History of the rolls of the party: who, what, formula, total. The same list
// serves the popup and, in large print (size="tv"), the TV screen.
export default function RollHistory({ entries, labels, size = "default", headingLevel = 3 }) {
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
            </li>
          ))}
        </ol>
      )}
    </section>
  )
}

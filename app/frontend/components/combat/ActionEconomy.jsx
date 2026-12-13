import Icon from "./Icon"

const TYPES = ["action", "bonus", "reaction"]

// The three actions of a turn, each available or used. The state is a word and
// a pictogram, never the colour alone. The server tracks what is spent.
//   available: { action: true, bonus: true, reaction: false }
export default function ActionEconomy({ available, labels }) {
  return (
    <section className="action-economy ds-plane ds-e2" aria-labelledby="action-economy-title">
      <h2 id="action-economy-title" className="action-economy__title">
        {labels.title}
      </h2>
      <ul className="action-economy__list">
        {TYPES.map((type) => {
          const free = Boolean(available[type])
          return (
            <li key={type} className={`action-economy__item${free ? "" : " action-economy__item--used"}`}>
              <span className="action-economy__mark" aria-hidden="true">
                {free && <Icon name="check" />}
              </span>
              <span className="action-economy__name">{labels[type]}</span>
              <span className="action-economy__state">{free ? labels.available : labels.used}</span>
            </li>
          )
        })}
      </ul>
    </section>
  )
}

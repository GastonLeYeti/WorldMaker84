import { fill } from "../../lib/fill"
import DieSwatch from "./DieSwatch"

// Key of the table: the dice of each player (colour and finish, seen by all).
// The colour never stands alone: its name and the finish are written.
export default function PlayerDiceKey({ players, labels }) {
  const text = labels.key
  return (
    <section className="dice-key" aria-labelledby="dice-key-title">
      <h3 id="dice-key-title" className="dice-section-title">{text.title}</h3>
      {players.length === 0 ? (
        <p className="ds-field__hint">{text.empty}</p>
      ) : (
        <ul className="dice-key__list">
          {players.map((player) => (
            <li key={player.id} className="dice-key__item">
              <DieSwatch color={player.color} finish={player.finish} offline={player.online === false} />
              <span className="dice-key__text">
                <span className="dice-key__name">
                  {player.name}
                  {player.you ? ` (${text.you})` : ""}
                  {player.online === false ? ` · ${text.offline}` : ""}
                </span>
                <span className="dice-key__style">{fill(text.style, { color: labels.colors[player.color], finish: labels.finishes[player.finish].toLowerCase() })}</span>
              </span>
            </li>
          ))}
        </ul>
      )}
    </section>
  )
}

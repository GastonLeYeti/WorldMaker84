import { useId, useState } from "react"
import { combatUrls, sendJson } from "../../lib/combatRequests"
import { fill } from "../../lib/fill"
import HpMeter from "./HpMeter"
import Icon from "./Icon"

const ARROWS = { ArrowRight: [1, 0], ArrowLeft: [-1, 0], ArrowDown: [0, 1], ArrowUp: [0, -1] }

// Game master panel of the creatures on the map. A creature of the bestiary
// of the universe is placed on a cell given by its column and row (a press on
// the map fills them: +pickedCell+); each instance on the map is listed with
// its cell and hit points, moved with the arrow keys (or dragged on the map)
// and removed. The server checks the cell and answers the instance as it
// stands; a refusal is reported through +onError+.
//   creatures: [{ id, name, hit_points }]  creatureTokens: [{ id, x, y, label, hit_points }]
export default function CreaturePanel({ partyId, creatures, creatureTokens, pickedCell, labels, hpLabels, onSaved, onRemoved, onError }) {
  const urls = combatUrls(partyId)
  const creatureId = useId()
  const columnId = useId()
  const rowId = useId()
  const [creature, setCreature] = useState(creatures[0]?.id ?? "")
  const [cell, setCell] = useState({ column: "", row: "" })
  const [lastPick, setLastPick] = useState(pickedCell)
  if (pickedCell !== lastPick) {
    setLastPick(pickedCell)
    if (pickedCell) setCell({ column: String(pickedCell.x + 1), row: String(pickedCell.y + 1) })
  }

  const save = async (method, url, body) => {
    onError("")
    const result = await sendJson(method, url, body)
    if (!result.ok) {
      onError(result.reason || labels.failed)
      return false
    }
    if (result.data?.creature_token) onSaved(result.data.creature_token)
    return true
  }
  const place = (event) => {
    event.preventDefault()
    save("POST", urls.creatureTokens, { creature_id: creature, x: Number(cell.column) - 1, y: Number(cell.row) - 1 })
  }
  const step = (token) => (event) => {
    const delta = ARROWS[event.key]
    if (!delta) return
    event.preventDefault()
    save("PATCH", urls.creatureToken(token.id), { x: token.x + delta[0], y: token.y + delta[1] })
  }
  const remove = async (token) => {
    onError("")
    const result = await sendJson("DELETE", urls.creatureToken(token.id))
    if (result.ok) onRemoved(token.id)
    else onError(result.reason || labels.failed)
  }

  return (
    <section className="map-hud__panel creature-panel ds-plane ds-e2" aria-labelledby="creature-panel-title">
      <h2 id="creature-panel-title" className="map-hud__title">
        {labels.title}
      </h2>
      {creatures.length === 0 ? (
        <p className="map-hud__note">{labels.empty_bestiary}</p>
      ) : (
        <form className="creature-panel__form" onSubmit={place}>
          <label htmlFor={creatureId} className="map-hud__label">
            {labels.creature}
          </label>
          <select id={creatureId} className="ds-field__input" value={creature} onChange={(event) => setCreature(Number(event.target.value))}>
            {creatures.map((entry) => (
              <option key={entry.id} value={entry.id}>
                {fill(labels.creature_option, { name: entry.name, hit_points: entry.hit_points })}
              </option>
            ))}
          </select>
          <div className="creature-panel__cell">
            <span>
              <label htmlFor={columnId} className="map-hud__label">
                {labels.column}
              </label>
              <input id={columnId} className="ds-field__input" type="number" inputMode="numeric" min="1" value={cell.column} onChange={(event) => setCell({ ...cell, column: event.target.value })} />
            </span>
            <span>
              <label htmlFor={rowId} className="map-hud__label">
                {labels.row}
              </label>
              <input id={rowId} className="ds-field__input" type="number" inputMode="numeric" min="1" value={cell.row} onChange={(event) => setCell({ ...cell, row: event.target.value })} />
            </span>
          </div>
          <p className="map-hud__note">{labels.place_hint}</p>
          <button type="submit" className="ds-button ds-button--secondary" disabled={!creature || !cell.column || !cell.row}>
            {labels.place}
          </button>
        </form>
      )}
      {creatureTokens.length > 0 && (
        <ul className="creature-panel__list" aria-label={labels.list}>
          {creatureTokens.map((token) => (
            <li key={token.id} className="creature-panel__item">
              <button type="button" className="ds-button ds-button--secondary creature-panel__where" onKeyDown={step(token)} title={labels.move_hint}>
                {fill(labels.cell, { label: token.label, x: token.x + 1, y: token.y + 1 })}
              </button>
              <button type="button" className="ds-icon-button" aria-label={fill(labels.remove, { name: token.label })} onClick={() => remove(token)}>
                <Icon name="close" />
              </button>
              {token.hit_points && <HpMeter current={token.hit_points.current} max={token.hit_points.max} state={token.hit_points.state} labels={hpLabels} />}
            </li>
          ))}
        </ul>
      )}
    </section>
  )
}

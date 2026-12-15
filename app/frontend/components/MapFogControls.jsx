import { useId, useState } from "react"
import { fill } from "../lib/fill"
import { requestFogMemory, requestVisionAdjustment } from "../lib/fogSettings"

const MIN_ADJUSTMENT = -10
const MAX_ADJUSTMENT = 10

// Signed text of an adjustment: "+3", "−2", "0" (a real minus sign).
const signed = (value) => (value > 0 ? `+${value}` : value < 0 ? `−${Math.abs(value)}` : "0")

// Memory of the fog: a switch whose value is the one the server answered. The
// browser computes nothing: it asks, and shows what the server accepted.
function MemorySwitch({ memory, label, onToggle }) {
  return (
    <div className="ds-switch">
      <button type="button" role="switch" aria-checked={memory} className="ds-switch__label ds-switch__button" onClick={onToggle}>
        <span className="ds-switch__track" aria-hidden="true" />
        {label}
      </button>
    </div>
  )
}

// Breakdown of the radius of one character and its two steppers.
function VisionEntry({ entry, labels, onStep }) {
  const nameId = useId()
  const names = { name: entry.name }
  const rows = [
    ["base", entry.base],
    ["skill", entry.skill],
    ["items", entry.items],
    ["adjustment", signed(entry.adjustment)],
    ["total", entry.total],
  ]
  return (
    <li className="map-fog__entry">
      <div role="group" aria-labelledby={nameId} className="map-fog__group">
        <strong id={nameId} className="map-fog__name">
          {entry.name}
        </strong>
        <dl className="map-fog__breakdown">
          {rows.map(([key, value]) => (
            <div key={key} className={key === "total" ? "map-fog__row map-fog__row--total" : "map-fog__row"}>
              <dt>{labels[key]}</dt>
              <dd>{value}</dd>
            </div>
          ))}
        </dl>
        <div className="map-fog__steppers">
          <button type="button" className="ds-button ds-button--secondary" aria-label={fill(labels.decrease, names)} disabled={entry.adjustment <= MIN_ADJUSTMENT} onClick={() => onStep(entry, -1)}>
            <span aria-hidden="true">−</span>
          </button>
          <button type="button" className="ds-button ds-button--secondary" aria-label={fill(labels.increase, names)} disabled={entry.adjustment >= MAX_ADJUSTMENT} onClick={() => onStep(entry, 1)}>
            <span aria-hidden="true">+</span>
          </button>
        </div>
      </div>
    </li>
  )
}

// Settings of the fog for the game master, in the Partie panel: memory of the
// fog and manual adjustment of the vision radius of each character. Every
// change is an HTTP request; the control shows the answer of the server, and a
// refusal keeps the previous value and is announced.
export default function MapFogControls({ partyId, memory, vision, labels, onMemory, onVision }) {
  const [failed, setFailed] = useState(false)

  async function toggle() {
    setFailed(false)
    const answer = await requestFogMemory(partyId, !memory)
    if (answer) onMemory(answer.fog_memory)
    else setFailed(true)
  }

  async function step(entry, delta) {
    setFailed(false)
    const answer = await requestVisionAdjustment(partyId, entry.id, entry.adjustment + delta)
    if (answer?.vision) onVision(answer.vision)
    else setFailed(true)
  }

  return (
    <div className="map-fog">
      <MemorySwitch memory={memory} label={labels.memory} onToggle={toggle} />
      {vision.length > 0 && (
        <section aria-labelledby="map-fog-vision-title" className="map-fog__vision">
          <h3 id="map-fog-vision-title" className="map-hud__label">
            {labels.vision_title}
          </h3>
          <ul className="map-fog__list">
            {vision.map((entry) => (
              <VisionEntry key={entry.id} entry={entry} labels={labels} onStep={step} />
            ))}
          </ul>
        </section>
      )}
      {failed && (
        <p role="alert" className="map-island__alert">
          {labels.failed}
        </p>
      )}
    </div>
  )
}

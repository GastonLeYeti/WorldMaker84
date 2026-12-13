import { useId, useState } from "react"
import { enableSound } from "./diceSound"
import { readSoundPreference, writeSoundPreference } from "./soundPreference"

// Sound of the dice: off by default, a preference of this browser only (never
// saved on the account). Turning it on starts the audio on the user's gesture.
export default function SoundToggle({ labels, onChange }) {
  const text = labels.sound
  const id = useId()
  const [on, setOn] = useState(readSoundPreference)

  const change = (event) => {
    const wanted = event.target.checked
    const next = wanted ? enableSound() : false
    setOn(next)
    writeSoundPreference(next)
    onChange?.(next)
  }

  return (
    <div className="dice-sound">
      <div className="ds-switch">
        <input id={id} type="checkbox" className="ds-switch__input ds-visually-hidden" checked={on} onChange={change} aria-describedby={`${id}-hint`} />
        <label htmlFor={id} className="ds-switch__label">
          <span className="ds-switch__track" aria-hidden="true" />
          {text.label}
        </label>
      </div>
      <p id={`${id}-hint`} className="ds-field__hint">{text.hint}</p>
    </div>
  )
}

import { useEffect, useId, useRef, useState } from "react"
import { fill } from "../../lib/fill"
import Segmented from "../Segmented"
import DieSwatch from "./DieSwatch"
import { createPreviewEngine } from "./dicePreviewEngine"
import { hasWebGL } from "./diceTrayEngine"
import { DEFAULT_STYLE, DICE_COLORS, DICE_FINISHES, normalizeStyle } from "./diceStyle"

// Preview of the d20 in a style: a small WebGL die, or the plain silhouette
// where WebGL is missing.
function DicePreview({ style, labels }) {
  const canvasRef = useRef(null)
  const engineRef = useRef(null)
  const [webgl] = useState(hasWebGL)
  const text = labels.style_editor

  useEffect(() => {
    if (!webgl) return undefined
    let cancelled = false
    let created = null
    createPreviewEngine(canvasRef.current).then((engine) => {
      if (cancelled) { engine.destroy(); return }
      created = engine
      engineRef.current = engine
      engine.show(style)
    }).catch(() => {})
    return () => { cancelled = true; engineRef.current = null; created?.destroy() }
    // The engine is created once; style changes are applied by the next effect.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [webgl])

  useEffect(() => { engineRef.current?.show(style) }, [style])

  const alt = fill(text.preview_alt, { color: labels.colors[style.color], finish: labels.finishes[style.finish].toLowerCase() })
  return (
    <div className="dice-style__preview" role="img" aria-label={alt}>
      {webgl ? <canvas ref={canvasRef} className="dice-style__canvas" width="132" height="132" /> : <DieSwatch color={style.color} finish={style.finish} />}
    </div>
  )
}

// Editor of the look of a player's dice: one of 8 colours, one of 4 finishes,
// with a d20 preview. The choice is static for now (no account data yet): the
// caller keeps it through onChange.
export default function DiceStyleEditor({ initial = DEFAULT_STYLE, onChange, labels }) {
  const text = labels.style_editor
  const id = useId()
  const [style, setStyle] = useState(() => normalizeStyle(initial))

  const update = (patch) => {
    const next = { ...style, ...patch }
    setStyle(next)
    onChange?.(next)
  }

  return (
    <section className="dice-style" aria-labelledby={`${id}-title`}>
      <h3 id={`${id}-title`} className="dice-section-title">{text.title}</h3>
      <div className="dice-style__body">
        <DicePreview style={style} labels={labels} />
        <div className="dice-style__controls">
          <fieldset className="dice-style__colors">
            <legend className="ds-field__label">{text.color}</legend>
            <div className="dice-style__swatches">
              {DICE_COLORS.map((color) => (
                <label key={color} className="dice-color">
                  <input type="radio" name={`${id}-color`} className="dice-color__input ds-visually-hidden" value={color} checked={style.color === color} onChange={() => update({ color })} />
                  <span className={`dice-color__chip dice-hue--${color}`} aria-hidden="true" />
                  <span className="ds-visually-hidden">{labels.colors[color]}</span>
                </label>
              ))}
            </div>
            <p className="ds-field__hint">{fill(text.current, { color: labels.colors[style.color] })}</p>
          </fieldset>
          <div className="dice-style__finish">
            <span id={`${id}-finish`} className="ds-field__label">{text.finish}</span>
            <Segmented labelledBy={`${id}-finish`} options={DICE_FINISHES.map((f) => [f, labels.finishes[f]])} value={style.finish} onChange={(finish) => update({ finish })} />
          </div>
          <p className="ds-field__hint">{text.hint}</p>
        </div>
      </div>
    </section>
  )
}

import { useEffect, useLayoutEffect, useRef, useState } from "react"
import { fill } from "../../lib/fill"
import { createTrayEngine, hasWebGL } from "./diceTrayEngine"

// Value above a die: positioned through the CSSOM (the CSP forbids style
// attributes), from the anchor the scene measured.
function ValueTag({ anchor, dropped, children }) {
  const ref = useRef(null)
  useLayoutEffect(() => {
    ref.current.style.setProperty("--tag-x", `${anchor.x}px`)
    ref.current.style.setProperty("--tag-y", `${anchor.y}px`)
  }, [anchor.x, anchor.y])
  return <span ref={ref} className={`dice-tray__tag${dropped ? " dice-tray__tag--dropped" : ""}`}>{children}</span>
}

// Plain display of the values, without WebGL or after a failure of the 3D.
function DiceFallback({ roll, labels }) {
  return (
    <ul className="dice-tray__fallback">
      {roll.dice.map((die, i) => (
        <li key={i} className={`dice-tray__fallback-die${die.dropped ? " dice-tray__fallback-die--dropped" : ""}`}>
          {die.dropped ? <s>{fill(labels.tray.value, die)}<span className="ds-visually-hidden"> {labels.readout.discarded}</span></s> : fill(labels.tray.value, die)}
        </li>
      ))}
    </ul>
  )
}

// 3D tray of the dice: WebGL canvas and physics of cannon-es, replayed from a
// seed. The values (and the dice that do not count) are imposed by +roll+, which
// comes from the server: the client only animates until the face up shows them.
// The physics runs in a Web Worker; three.js is imported when the tray mounts
// (the popup opening). Without WebGL the values are shown in plain; under
// prefers-reduced-motion the result is shown at once.
export default function DiceTray3D({ roll, labels, soundOn = false, onSettled, plain: forcePlain = false, instant = false }) {
  const canvasRef = useRef(null)
  const engineRef = useRef(null)
  const rollRef = useRef(roll)
  const settledRef = useRef(onSettled)
  const soundRef = useRef(soundOn)
  const [webgl] = useState(() => !forcePlain && hasWebGL())
  const [failed, setFailed] = useState(false)
  const [ready, setReady] = useState(false)
  // Where the values go, for the roll that has landed (a new roll hides them).
  const [landing, setLanding] = useState({ roll: null, anchors: [] })
  const text = labels.tray
  const landed = landing.roll !== null && landing.roll === roll
  const anchors = landed ? landing.anchors : []

  useEffect(() => {
    soundRef.current = soundOn
    rollRef.current = roll
    settledRef.current = onSettled
  })

  useEffect(() => {
    if (!webgl) return undefined
    let cancelled = false
    let created = null
    const canvas = canvasRef.current
    const hooks = {
      soundOn: () => soundRef.current,
      onLand: (list) => { setLanding({ roll: rollRef.current, anchors: list }); settledRef.current?.(rollRef.current) },
      onMove: (list) => setLanding((current) => ({ ...current, anchors: list })),
    }
    createTrayEngine(canvas, hooks).then((engine) => {
      if (cancelled) { engine.destroy(); return }
      created = engine
      engineRef.current = engine
      setReady(true)
    }).catch(() => { if (!cancelled) setFailed(true) })
    return () => { cancelled = true; engineRef.current = null; created?.destroy() }
  }, [webgl])

  useEffect(() => {
    if (!ready || !roll) return
    engineRef.current.throwRoll(roll, { instant }).catch(() => setFailed(true))
    // A change of +instant+ alone never relaunches the throw.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [ready, roll])

  useEffect(() => {
    if (!ready) return undefined
    const refresh = (retheme) => engineRef.current?.refresh(retheme)
    const resize = typeof ResizeObserver === "undefined" ? null : new ResizeObserver(() => refresh(false))
    resize?.observe(canvasRef.current)
    const theme = new MutationObserver(() => refresh(true))
    theme.observe(document.documentElement, { attributes: true, attributeFilter: ["data-theme"] })
    const media = window.matchMedia?.("(prefers-color-scheme: dark)")
    const onMedia = () => refresh(true)
    media?.addEventListener?.("change", onMedia)
    return () => { resize?.disconnect(); theme.disconnect(); media?.removeEventListener?.("change", onMedia) }
  }, [ready])

  const plain = !webgl || failed
  useEffect(() => {
    if (plain && roll) settledRef.current?.(roll)
  }, [plain, roll])
  const summary = roll ? fill(text.throw, { dice: roll.dice.map((d) => fill(text.value, d)).join(", ") }) : text.label
  return (
    <div className="dice-tray" data-phase={plain ? "plain" : landed ? "landed" : ready ? "rolling" : "loading"}>
      {plain ? (
        <div className="dice-tray__plain" role="group" aria-label={summary}>
          <p className="ds-field__hint">{failed ? text.error : text.fallback}</p>
          {roll && <DiceFallback roll={roll} labels={labels} />}
        </div>
      ) : (
        <div className="dice-tray__stage">
          <canvas ref={canvasRef} className="dice-tray__canvas" role="img" aria-label={summary} />
          {!ready && <p className="dice-tray__loading ds-field__hint" role="status">{text.loading}</p>}
          {landed && roll && (
            <div className="dice-tray__tags" aria-hidden="true">
              {anchors.map((anchor, i) => (
                <ValueTag key={i} anchor={anchor} dropped={roll.dice[i].dropped}>{roll.dice[i].value}</ValueTag>
              ))}
            </div>
          )}
        </div>
      )}
    </div>
  )
}

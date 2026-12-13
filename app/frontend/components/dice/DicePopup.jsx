import { useEffect, useId, useRef, useState } from "react"
import Segmented from "../Segmented"
import AdvantageSelector from "./AdvantageSelector"
import DiceComposer from "./DiceComposer"
import DiceTray3D from "./DiceTray3D"
import PhysicalRollEntry from "./PhysicalRollEntry"
import PlayerDiceKey from "./PlayerDiceKey"
import RollHistory from "./RollHistory"
import RollModifier from "./RollModifier"
import RollReadout from "./RollReadout"
import SoundToggle from "./SoundToggle"
import { enableSound } from "./diceSound"
import { compositionSize, resolveAdvType, resolveMode, throwLayout } from "./diceRules"
import { readSoundPreference } from "./soundPreference"

// Dice popup: composition, advantage by type, modifier, virtual or physical
// roll, 3D tray, result, history and the key of the players' dice, in the
// modal e3 <dialog> (focus trapped and Escape handled by the browser). The
// server rolls: +onRoll(request)+ resolves with the roll it decided.
export default function DicePopup({ labels, onRoll, players = [], history = [], initialCounts = { d20: 1 }, modifierBounds = {}, startOpen = false }) {
  const text = labels.popup
  const id = useId()
  const dialogRef = useRef(null)
  const [open, setOpen] = useState(startOpen)
  const [counts, setCounts] = useState(initialCounts)
  const [mode, setMode] = useState("normal")
  const [advType, setAdvType] = useState("d20")
  const [modifier, setModifier] = useState(0)
  const [kind, setKind] = useState("virtual")
  const [soundOn, setSoundOn] = useState(readSoundPreference)
  const [roll, setRoll] = useState(null)
  const [result, setResult] = useState(null)
  const [entries, setEntries] = useState(history)
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState(null)
  const [lastRequest, setLastRequest] = useState(null)

  useEffect(() => {
    const dialog = dialogRef.current
    if (open && !dialog.open) dialog.showModal()
    if (!open && dialog.open) dialog.close()
  }, [open])

  const change = (next) => {
    const nextMode = resolveMode(next, mode)
    setCounts(next)
    setMode(nextMode)
    setAdvType(resolveAdvType(next, advType) ?? advType)
  }

  const settle = (settled) => {
    setBusy(false)
    setResult(settled)
    setEntries((list) => (list.some((e) => e.id === settled.id) ? list : [{ id: settled.id, who: settled.who, kind: settled.kind, result: settled }, ...list]))
  }

  const send = async (request) => {
    setBusy(true)
    setError(null)
    setResult(null)
    setLastRequest(request)
    if (soundOn) enableSound()
    try {
      const response = await onRoll(request)
      if (request.kind === "physical") { setRoll(null); settle({ ...response, kind: "physical" }) } else setRoll({ ...response, kind: "virtual" })
    } catch {
      setBusy(false)
      setError(text.error)
    }
  }

  const request = { kind, counts, mode, advType: resolveAdvType(counts, advType), modifier }
  const physicalTypes = throwLayout(counts, "normal", advType).types
  const kindOptions = [["virtual", text.virtual], ["physical", text.physical]]

  return (
    <>
      <button type="button" className="ds-button ds-button--primary" onClick={() => setOpen(true)}>{text.open}</button>
      <dialog ref={dialogRef} className="ds-popup dice-popup" aria-labelledby={`${id}-title`} aria-modal="true" onClose={() => setOpen(false)}>
        <div className="dice-popup__head">
          <h2 id={`${id}-title`} className="ds-popup__title">{text.title}</h2>
          <button type="button" className="ds-button ds-button--tertiary" onClick={() => setOpen(false)}>{text.close}</button>
        </div>
        {open && (
          <div className="dice-popup__body">
            <div className="dice-popup__controls">
              <div className="dice-popup__kind">
                <span id={`${id}-kind`} className="ds-field__label">{text.mode}</span>
                <Segmented labelledBy={`${id}-kind`} options={kindOptions} value={kind} onChange={setKind} />
              </div>
              <DiceComposer counts={counts} onChange={change} mode={mode} advType={advType} modifier={modifier} labels={labels} />
              {kind === "virtual" ? (
                <>
                  <AdvantageSelector counts={counts} mode={mode} advType={advType} labels={labels} onChange={({ mode: m, advType: t }) => { setMode(m); setAdvType(t) }} />
                  <RollModifier value={modifier} onChange={setModifier} labels={labels} {...modifierBounds} />
                  <button type="button" className="ds-button ds-button--primary dice-popup__roll" disabled={busy || compositionSize(counts) === 0} onClick={() => send(request)}>
                    {busy ? text.rolling : text.roll}
                  </button>
                </>
              ) : (
                <>
                  <RollModifier value={modifier} onChange={setModifier} labels={labels} {...modifierBounds} />
                  <PhysicalRollEntry types={physicalTypes} labels={labels} onSubmit={(values) => send({ ...request, mode: "normal", values })} />
                </>
              )}
              {error && (
                <p className="ds-field__error" role="alert">
                  {error}{" "}
                  <button type="button" className="ds-button ds-button--tertiary" onClick={() => send(lastRequest)}>{text.retry}</button>
                </p>
              )}
            </div>
            <div className="dice-popup__table">
              <DiceTray3D roll={roll} labels={labels} soundOn={soundOn} onSettled={settle} />
              <RollReadout result={result} labels={labels} />
            </div>
            <div className="dice-popup__side">
              <SoundToggle labels={labels} onChange={setSoundOn} />
              <PlayerDiceKey players={players} labels={labels} />
              <RollHistory entries={entries} labels={labels} />
            </div>
          </div>
        )}
      </dialog>
    </>
  )
}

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

// True when the visitor asks for no animation.
const prefersReducedMotion = () => window.matchMedia?.("(prefers-reduced-motion: reduce)")?.matches === true

// Dice popup: composition, advantage by type, modifier, virtual or physical
// roll, 3D tray, result, history and the key of the players' dice, in the
// modal e3 <dialog> (focus trapped and Escape handled by the browser). The
// server rolls: +onRoll(request)+ resolves with the roll it decided, or rejects; an error
// flagged `refusal` carries the server's own message, shown as is.
// +history+ (newest first) may grow after the mount; +openRequests+ opens the
// popup each time it increases (the trigger lives elsewhere in the page).
export default function DicePopup({ labels, onRoll, players = [], history = [], initialCounts = { d20: 1 }, modifierBounds = {}, startOpen = false, openRequests = 0 }) {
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
  const [own, setOwn] = useState([])
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState(null)
  const [lastRequest, setLastRequest] = useState(null)

  useEffect(() => {
    const dialog = dialogRef.current
    if (open && !dialog.open) dialog.showModal()
    if (!open && dialog.open) dialog.close()
  }, [open])

  // A new request of the page opens the popup (state adjusted during render).
  const [seenRequests, setSeenRequests] = useState(openRequests)
  if (openRequests !== seenRequests) {
    setSeenRequests(openRequests)
    setOpen(true)
  }

  const change = (next) => {
    const nextMode = resolveMode(next, mode)
    setCounts(next)
    setMode(nextMode)
    setAdvType(resolveAdvType(next, advType) ?? advType)
  }

  const settle = (settled) => {
    setBusy(false)
    setResult(settled)
    setOwn((list) => (list.some((e) => e.id === settled.id) ? list : [{ id: settled.id, who: settled.who, kind: settled.kind, result: settled }, ...list]))
  }

  const send = async (request) => {
    setBusy(true)
    setError(null)
    setResult(null)
    setLastRequest(request)
    if (soundOn) enableSound()
    try {
      const response = await onRoll(request)
      if (request.kind === "physical" || prefersReducedMotion()) { setRoll(null); settle({ ...response, kind: request.kind }) } else setRoll({ ...response, kind: "virtual" })
    } catch (failure) {
      setBusy(false)
      setError(failure?.refusal && failure.message ? failure.message : text.error)
    }
  }

  // The history of the table, plus the rolls settled here that it does not hold yet.
  const known = new Set(history.map((entry) => entry.id))
  const entries = [...own.filter((entry) => !known.has(entry.id)), ...history]
  // The roll being animated stays out of the history until its result is read.
  const listed = roll && !result ? entries.filter((entry) => entry.id !== roll.id) : entries
  const request = { kind, counts, mode, advType: resolveAdvType(counts, advType), modifier }
  const physicalTypes = throwLayout(counts, "normal", advType).types
  const kindOptions = [["virtual", text.virtual], ["physical", text.physical]]

  return (
    <>
      <button type="button" className="ds-button ds-button--primary dice-popup__trigger" onClick={() => setOpen(true)}>{text.open}</button>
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
              {players.length > 0 && <PlayerDiceKey players={players} labels={labels} />}
              <RollHistory entries={listed} labels={labels} />
            </div>
          </div>
        )}
      </dialog>
    </>
  )
}

import { useEffect, useId, useRef, useState } from "react"
import { combatUrls, reorderedIds, sendJson } from "../../lib/combatRequests"
import { fill } from "../../lib/fill"
import ActionToggles from "./ActionToggles"
import HitPointControl from "./HitPointControl"
import InitiativeOrder from "./InitiativeOrder"

// Key shared by the participants of a same tie (their ids, sorted), or null.
function tieKey(participant) {
  if (!participant.tied_with?.length) return null
  return [participant.id, ...participant.tied_with].sort((a, b) => a - b).join("-")
}

// Rows of InitiativeOrder from the game master projection.
function orderRows(combat) {
  return combat.participants.map((participant) => ({
    id: participant.id,
    name: participant.name,
    kind: participant.kind,
    initiative: participant.initiative,
    current: participant.current,
    tie: tieKey(participant),
    hp: participant.hit_points,
  }))
}

// Fighters present on the map: characters with a pawn, and creature instances.
// +characters+ come from the page ({ id, name, token_id }), the rest from the channel.
function presentFighters(characters, tokens, creatureTokens) {
  const pawnIds = new Set(tokens.map((token) => token.id))
  return [
    ...characters.filter((character) => pawnIds.has(character.token_id)).map((character) => ({ key: `character-${character.id}`, field: "character_id", id: character.id, name: character.name })),
    ...creatureTokens.map((token) => ({ key: `creature-${token.id}`, field: "creature_token_id", id: token.id, name: token.label })),
  ]
}

// Game master panel of the combat. Without combat: the fighters present on
// the map to check, then "roll the initiative". During a combat: the order
// (initiative totals, ties to reorder, hit points), next turn, the controls of
// one participant (actions, damage and healing, removal), adding a fighter,
// and the end. During the placement phase, closing it replaces next turn and
// nobody acts. +picked+ ({ id }) selects a participant from outside. Every change is an HTTP request; the panel shows the
// projection the server answers (+onCombat+) and never computes the order.
export default function CombatPanel({ partyId, combat, characters, tokens, creatureTokens, picked, labels, onCombat, onError }) {
  const urls = combatUrls(partyId)
  const run = async (method, url, body) => {
    onError("")
    const result = await sendJson(method, url, body)
    if (!result.ok) {
      onError(result.reason || labels.failed)
      return null
    }
    if (result.status === 204) onCombat(null)
    else if ("combat" in result.data) onCombat(result.data.combat)
    return result.data
  }

  return (
    <section className="map-hud__panel combat-panel ds-plane ds-e2" aria-labelledby="combat-panel-title">
      <h2 id="combat-panel-title" className="map-hud__title">
        {labels.title}
      </h2>
      {combat ? (
        <ActiveCombat picked={picked} combat={combat} urls={urls} run={run} onCombat={onCombat} fighters={presentFighters(characters, tokens, creatureTokens)} labels={labels} />
      ) : (
        <StartForm fighters={presentFighters(characters, tokens, creatureTokens)} labels={labels} onStart={(body) => run("POST", urls.combat, body)} />
      )}
    </section>
  )
}

// Choice of the participants, all checked by default.
function StartForm({ fighters, labels, onStart }) {
  const [unchecked, setUnchecked] = useState(() => new Set())
  const [placement, setPlacement] = useState(false)
  const [busy, setBusy] = useState(false)
  if (fighters.length === 0) return <p className="map-hud__note">{labels.no_fighter}</p>

  const chosen = fighters.filter((fighter) => !unchecked.has(fighter.key))
  const toggle = (key) => setUnchecked((previous) => {
    const next = new Set(previous)
    if (next.has(key)) next.delete(key)
    else next.add(key)
    return next
  })
  const submit = async (event) => {
    event.preventDefault()
    setBusy(true)
    await onStart({
      character_ids: chosen.filter((fighter) => fighter.field === "character_id").map((fighter) => fighter.id),
      creature_token_ids: chosen.filter((fighter) => fighter.field === "creature_token_id").map((fighter) => fighter.id),
      ...(placement && { placement: true }),
    })
    setBusy(false)
  }

  return (
    <form className="combat-panel__form" onSubmit={submit}>
      <fieldset className="combat-panel__fighters">
        <legend className="map-hud__label">{labels.start_title}</legend>
        {fighters.map((fighter) => (
          <div key={fighter.key} className="combat-panel__fighter">
            <input id={`combat-start-${fighter.key}`} type="checkbox" className="action-toggles__box" checked={!unchecked.has(fighter.key)} onChange={() => toggle(fighter.key)} />
            <label htmlFor={`combat-start-${fighter.key}`}>{fighter.name}</label>
          </div>
        ))}
      </fieldset>
      {labels.placement_option && (
        <div className="combat-panel__fighter">
          <input id="combat-start-placement" type="checkbox" className="action-toggles__box" checked={placement} aria-describedby="combat-start-placement-hint" onChange={(event) => setPlacement(event.target.checked)} />
          <label htmlFor="combat-start-placement">{labels.placement_option}</label>
        </div>
      )}
      {labels.placement_option && <p id="combat-start-placement-hint" className="map-hud__note">{labels.placement_option_hint}</p>}
      <button type="submit" className="ds-button ds-button--primary" disabled={busy || chosen.length === 0}>
        {labels.start}
      </button>
    </form>
  )
}

function ActiveCombat({ picked, combat, urls, run, onCombat, fighters, labels }) {
  const selectId = useId()
  const addId = useId()
  const current = combat.participants.find((participant) => participant.current)
  const [selectedId, setSelectedId] = useState(null)
  const [toAdd, setToAdd] = useState("")
  const controls = useRef(null)
  const placement = combat.phase === "placement"
  // Choosing somebody in the shown aim leads to his hit points.
  const [lastPicked, setLastPicked] = useState(picked)
  if (picked !== lastPicked) {
    setLastPicked(picked)
    setSelectedId(picked?.id ?? null)
  }
  useEffect(() => {
    if (picked) controls.current?.querySelector("select")?.focus()
  }, [picked])
  const [ending, setEnding] = useState(false)
  const selected = combat.participants.find((participant) => participant.id === selectedId) ?? current ?? combat.participants[0]
  const fighting = new Set(combat.participants.map((participant) => (participant.character_id ? `character-${participant.character_id}` : `creature-${participant.creature_token_id}`)))
  const addable = fighters.filter((fighter) => !fighting.has(fighter.key))

  const move = (id, direction) => run("PATCH", urls.order, { participant_ids: reorderedIds(combat.participants, id, direction) })
  // The answer of the server replaces the values of the participant at once;
  // the broadcast that follows carries the same projection.
  const patchSelected = (values) =>
    onCombat({ ...combat, participants: combat.participants.map((participant) => (participant.id === selected.id ? { ...participant, ...values } : participant)) })
  const setAction = async (field, used) => {
    const data = await run("PATCH", urls.participant(selected.id), { [field]: used })
    if (data?.actions) patchSelected({ actions: data.actions })
  }
  const applyHitPoints = async (change, amount) => {
    const url = selected.character_id ? urls.characterHitPoints(selected.character_id) : urls.creatureHitPoints(selected.creature_token_id)
    const data = await run("PATCH", url, { change, amount })
    if (data?.hit_points) patchSelected({ hit_points: data.hit_points })
    return Boolean(data)
  }
  const add = async () => {
    const fighter = addable.find((entry) => entry.key === toAdd)
    if (fighter && (await run("POST", urls.participants, { [fighter.field]: fighter.id }))) setToAdd("")
  }

  return (
    <>
      <InitiativeOrder round={combat.round} participants={orderRows(combat)} labels={labels.initiative_order} status={placement ? labels.placement : undefined} showHp onMove={move} />
      {placement && <p className="map-hud__note">{labels.placement_gm_hint}</p>}
      <button type="button" className="ds-button ds-button--primary" onClick={() => (placement ? run("DELETE", urls.placement) : run("POST", urls.nextTurn))} disabled={combat.participants.length === 0}>
        {placement ? labels.placement_close : labels.next_turn}
      </button>

      {selected && (
        <div className="combat-panel__block" ref={controls}>
          <label htmlFor={selectId} className="map-hud__label">
            {labels.target}
          </label>
          <select id={selectId} className="ds-field__input" value={selected.id} onChange={(event) => setSelectedId(Number(event.target.value))}>
            {combat.participants.map((participant) => (
              <option key={participant.id} value={participant.id}>
                {participant.name}
              </option>
            ))}
          </select>
          <ActionToggles disabled={placement} actions={selected.actions} labels={labels} onChange={setAction} legend={fill(labels.actions_of, { name: selected.name })} />
          <HitPointControl name={selected.name} hitPoints={selected.hit_points} labels={labels} hpLabels={labels.initiative_order} onApply={applyHitPoints} />
          <button type="button" className="ds-button ds-button--secondary" onClick={() => run("DELETE", urls.participant(selected.id))}>
            {fill(labels.remove, { name: selected.name })}
          </button>
        </div>
      )}

      <div className="combat-panel__block">
        <label htmlFor={addId} className="map-hud__label">
          {labels.add_title}
        </label>
        {addable.length === 0 ? (
          <p className="map-hud__note">{labels.none_to_add}</p>
        ) : (
          <div className="combat-panel__row">
            <select id={addId} className="ds-field__input" value={toAdd} onChange={(event) => setToAdd(event.target.value)}>
              <option value="">{labels.add_choose}</option>
              {addable.map((fighter) => (
                <option key={fighter.key} value={fighter.key}>
                  {fighter.name}
                </option>
              ))}
            </select>
            <button type="button" className="ds-button ds-button--secondary" disabled={!toAdd} onClick={add}>
              {labels.add}
            </button>
          </div>
        )}
      </div>

      <div className="combat-panel__block">
        {ending ? (
          <div className="combat-panel__row" role="group" aria-label={labels.end_confirm}>
            <p className="map-hud__note">{labels.end_confirm}</p>
            <button type="button" className="ds-button ds-button--danger" onClick={() => run("DELETE", urls.combat)}>
              {labels.end_confirmed}
            </button>
            <button type="button" className="ds-button ds-button--tertiary" onClick={() => setEnding(false)}>
              {labels.cancel}
            </button>
          </div>
        ) : (
          <button type="button" className="ds-button ds-button--danger" onClick={() => setEnding(true)}>
            {labels.end}
          </button>
        )}
      </div>
    </>
  )
}

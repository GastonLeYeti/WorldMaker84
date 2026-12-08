import { useEffect, useId, useRef, useState } from "react"
import { postJson, readErrors } from "../lib/mapRequests"
import MapPreview from "./MapPreview"
import MapSizeField, { presetSize, sizeValues, SIZE_PRESETS } from "./MapSizeField"
import Segmented from "./Segmented"

const NO_ERRORS = { fields: {}, general: [] }
const CITY_OPTIONS = [0, 1, 2].map((count) => [String(count), String(count)])
const DEFAULT_SETTINGS = { size: presetSize(SIZE_PRESETS[1]), ambiance: null, cities: "1", density: 50 }

// Request answers turned into what a section shows: the errors of a refused
// request (by field, then without field), "" when it went through.
function failure(result, labels) {
  const errors = readErrors(result.data)
  if (errors.general.length === 0 && Object.keys(errors.fields).length === 0) return { fields: {}, general: [labels.request_failed ?? ""] }
  return errors
}

// Messages written next to one field, referenced by the field's aria-describedby.
function FieldMessages({ id, messages }) {
  if (!messages?.length) return null
  return (
    <p id={id} className="ds-field__error">
      {messages.join(" ")}
    </p>
  )
}

// Messages that name no field, announced at once.
function GeneralErrors({ messages }) {
  const shown = messages.filter(Boolean)
  if (shown.length === 0) return null
  return (
    <p role="alert" className="map-island__alert">
      {shown.join(" ")}
    </p>
  )
}

// Request parameters of a draw (what the server validates).
function drawParams(settings) {
  return {
    ...sizeValues(settings.size),
    ambiance: settings.ambiance,
    cities: settings.cities,
    density: settings.density,
  }
}

// Generate route: settings, preview of the draw, re-roll, keep. The draw
// is asked to the server (nothing is written); the draw kept is the one on
// screen, identified by its seed.
function GenerateSection({ partyId, labels, ambiances, onSaved }) {
  const titleId = useId()
  const ids = useId()
  const [settings, setSettings] = useState({ ...DEFAULT_SETTINGS, ambiance: ambiances[0] })
  const [preview, setPreview] = useState(null)
  const [errors, setErrors] = useState(NO_ERRORS)
  const [busy, setBusy] = useState(false)
  const alive = useRef(true)
  const stale = preview !== null && JSON.stringify(preview.params) !== JSON.stringify(drawParams(settings))

  useEffect(() => {
    alive.current = true
    reroll(settings)
    return () => {
      alive.current = false
    }
  }, []) // eslint-disable-line react-hooks/exhaustive-deps

  const update = (changes) => setSettings((current) => ({ ...current, ...changes }))

  // Asks a new draw (no seed: the server draws one) and shows it.
  async function reroll(current = settings) {
    setBusy(true)
    const params = drawParams(current)
    const result = await postJson(`/parties/${partyId}/map_preview`, params)
    if (!alive.current) return
    setBusy(false)
    if (result.ok) {
      setErrors(NO_ERRORS)
      setPreview({ seed: result.data.seed, map: result.data, params })
    } else {
      setPreview(null)
      setErrors(failure(result, labels))
    }
  }

  // Saves the draw on screen, from its own settings and seed.
  async function keep() {
    setBusy(true)
    const result = await postJson(`/parties/${partyId}/map`, { mode: "generated", seed: preview.seed, ...preview.params })
    if (!alive.current) return
    setBusy(false)
    if (result.ok) onSaved(result.data)
    else setErrors(failure(result, labels))
  }

  const ambianceOptions = ambiances.map((key) => [key, labels.ambiances[key]])
  const describe = (field, ...extra) => [errors.fields[field]?.length ? `${ids}-${field}-error` : null, ...extra].filter(Boolean).join(" ")

  return (
    <section aria-labelledby={titleId} className="map-generation__section map-generation__section--primary">
      <div className="map-generation__settings">
        <h3 id={titleId} className="map-generation__title">
          {labels.generate_title}
        </h3>
        <MapSizeField labels={labels} size={settings.size} errors={errors.fields} onChange={(size) => update({ size })} />
        <div className="map-generation__field">
          <span id={`${ids}-ambiance-label`} className="ds-field__label">
            {labels.ambiance}
          </span>
          <Segmented
            labelledBy={`${ids}-ambiance-label`}
            describedBy={describe("ambiance")}
            options={ambianceOptions}
            value={settings.ambiance}
            onChange={(ambiance) => update({ ambiance })}
          />
          <FieldMessages id={`${ids}-ambiance-error`} messages={errors.fields.ambiance} />
        </div>
        <div className="map-generation__field">
          <span className="map-generation__label-line">
            <span id={`${ids}-cities-label`} className="ds-field__label">
              {labels.cities}
            </span>
            <span id={`${ids}-cities-hint`} className="ds-field__hint">
              {labels.cities_hint}
            </span>
          </span>
          <Segmented
            labelledBy={`${ids}-cities-label`}
            describedBy={describe("cities", `${ids}-cities-hint`)}
            invalid={Boolean(errors.fields.cities?.length)}
            options={CITY_OPTIONS}
            value={settings.cities}
            onChange={(cities) => update({ cities })}
          />
          <FieldMessages id={`${ids}-cities-error`} messages={errors.fields.cities} />
        </div>
        <div className="map-generation__field">
          <label htmlFor={`${ids}-density`} className="ds-field__label">
            {labels.density}
          </label>
          <div className="map-generation__range">
            <input
              id={`${ids}-density`}
              type="range"
              min="0"
              max="100"
              value={settings.density}
              aria-invalid={errors.fields.density?.length ? "true" : undefined}
              aria-describedby={describe("density") || undefined}
              onChange={(event) => update({ density: event.target.value })}
            />
            <output htmlFor={`${ids}-density`}>{settings.density}</output>
          </div>
          <FieldMessages id={`${ids}-density-error`} messages={errors.fields.density} />
        </div>
        <p className="ds-field__hint">{labels.notice}</p>
      </div>
      <div className="map-generation__draw">
        <span className="ds-field__label">{labels.preview}</span>
        <MapPreview labels={labels} preview={preview} />
        {stale && <p className="ds-field__hint">{labels.stale}</p>}
        <GeneralErrors messages={errors.general} />
        <button type="button" className="ds-button ds-button--secondary" disabled={busy} onClick={() => reroll()}>
          {labels.reroll}
        </button>
        <button type="button" className="ds-button ds-button--primary ds-button--hero" disabled={busy || !preview || stale} onClick={keep}>
          {labels.use}
        </button>
      </div>
    </section>
  )
}

// Blank route: an empty grid of the chosen size.
function BlankSection({ partyId, labels, onSaved }) {
  const titleId = useId()
  const [size, setSize] = useState(presetSize(SIZE_PRESETS[0]))
  const [errors, setErrors] = useState(NO_ERRORS)
  const [busy, setBusy] = useState(false)
  const alive = useRef(true)
  useEffect(
    () => () => {
      alive.current = false
    },
    [],
  )

  async function open() {
    setBusy(true)
    const result = await postJson(`/parties/${partyId}/map`, { mode: "empty", ...sizeValues(size) })
    if (!alive.current) return
    setBusy(false)
    if (result.ok) onSaved(result.data)
    else setErrors(failure(result, labels))
  }

  return (
    <section aria-labelledby={titleId} className="map-generation__section">
      <h3 id={titleId} className="map-generation__title">
        {labels.blank_title}
      </h3>
      <p className="map-generation__text">{labels.blank_intro}</p>
      <MapSizeField labels={labels} size={size} errors={errors.fields} onChange={setSize} />
      <GeneralErrors messages={errors.general} />
      <button type="button" className="ds-button ds-button--secondary ds-button--hero" disabled={busy} onClick={open}>
        {labels.open_editor}
      </button>
    </section>
  )
}

// State of a table without map, for its game master: settings and preview of
// a draw, or a blank grid. The server draws, validates and saves; the screen
// only sends the choices and shows the answers. Once saved, +onSaved+ gets the
// map and the screen leaves.
export default function MapGeneration({ partyId, labels, onSaved }) {
  const ambiances = Object.keys(labels.ambiances ?? {})
  return (
    <div className="map-generation">
      <header className="map-generation__header">
        <h2 className="map-generation__heading">{labels.heading}</h2>
        <p className="map-generation__text">{labels.intro}</p>
      </header>
      <div className="map-generation__routes">
        <GenerateSection partyId={partyId} labels={labels} ambiances={ambiances} onSaved={onSaved} />
        <BlankSection partyId={partyId} labels={labels} onSaved={onSaved} />
      </div>
    </div>
  )
}

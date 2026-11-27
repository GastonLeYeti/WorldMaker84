import { useId } from "react"
import Segmented from "./Segmented"

export const SIZE_PRESETS = [
  [30, 20],
  [40, 30],
  [60, 40],
]
export const CUSTOM = "custom"

// Value of a preset segment, "30x20".
const presetKey = ([width, height]) => `${width}x${height}`

// Width and height asked by a size choice: numbers for a preset, the raw text
// for the custom size (the server owns the 1..100 bound).
export function sizeValues(size) {
  if (size.choice === CUSTOM) return { width: size.width, height: size.height }
  const [width, height] = size.choice.split("x").map(Number)
  return { width, height }
}

// Initial choice: the preset +preset+ ([width, height]).
export const presetSize = (preset) => ({ choice: presetKey(preset), width: "", height: "" })

// Errors of one field: the messages, written next to it.
function FieldErrors({ id, messages }) {
  if (!messages?.length) return null
  return (
    <p id={id} className="ds-field__error">
      {messages.join(" ")}
    </p>
  )
}

// One numeric input of the custom size, labelled, with its error.
function SizeInput({ id, label, value, errors, onChange }) {
  const errorId = `${id}-error`
  const invalid = Boolean(errors?.length)
  return (
    <div className="ds-field">
      <label className="ds-field__label" htmlFor={id}>
        {label}
      </label>
      <input
        id={id}
        className="ds-field__input"
        type="text"
        inputMode="numeric"
        value={value}
        aria-invalid={invalid ? "true" : undefined}
        aria-describedby={invalid ? errorId : undefined}
        onChange={(event) => onChange(event.target.value)}
      />
      <FieldErrors id={errorId} messages={errors} />
    </div>
  )
}

// Dimensions of a grid: the three preset sizes and the custom one (width and
// height fields). +errors+ holds the `field_errors` of the server.
export default function MapSizeField({ labels, size, errors, onChange }) {
  const id = useId()
  const custom = size.choice === CUSTOM
  const options = [...SIZE_PRESETS.map((preset) => [presetKey(preset), `${preset[0]} × ${preset[1]}`]), [CUSTOM, labels.custom_size]]
  const groupErrors = ["width", "height"].filter((field) => !custom && errors[field]?.length)
  const describedBy = groupErrors.map((field) => `${id}-${field}-group-error`).join(" ")

  return (
    <div className="map-generation__field">
      <span id={`${id}-label`} className="ds-field__label">
        {labels.size}
      </span>
      <Segmented
        labelledBy={`${id}-label`}
        describedBy={describedBy}
        options={options}
        value={size.choice}
        onChange={(choice) => onChange({ ...size, choice })}
      />
      {groupErrors.map((field) => (
        <FieldErrors key={field} id={`${id}-${field}-group-error`} messages={errors[field]} />
      ))}
      {custom && (
        <div className="map-generation__custom-size">
          <SizeInput id={`${id}-width`} label={labels.width} value={size.width} errors={errors.width} onChange={(width) => onChange({ ...size, width })} />
          <SizeInput id={`${id}-height`} label={labels.height} value={size.height} errors={errors.height} onChange={(height) => onChange({ ...size, height })} />
        </div>
      )}
    </div>
  )
}

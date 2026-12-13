import { useState } from "react"
import ActionEconomy from "../components/combat/ActionEconomy"
import ActionPicker from "../components/combat/ActionPicker"
import CombatModeToggle from "../components/combat/CombatModeToggle"
import FogLegend from "../components/combat/FogLegend"
import InitiativeOrder from "../components/combat/InitiativeOrder"
import MapEditorToolbar from "../components/combat/MapEditorToolbar"
import MapZoomControl from "../components/combat/MapZoomControl"
import MovementMeter from "../components/combat/MovementMeter"
import ReconnectIndicator from "../components/combat/ReconnectIndicator"
import TargetCard from "../components/combat/TargetCard"
import VisionRadiusStepper from "../components/combat/VisionRadiusStepper"

const noop = () => {}
const ZOOM_STEPS = [0.5, 0.75, 1, 1.5, 2]

// Controlled wrappers: a preview keeps the state a real screen would hold.
function CombatModePreview({ initial, ...props }) {
  const [mode, setMode] = useState(initial)
  return <CombatModeToggle mode={mode} onChange={setMode} {...props} />
}

function VisionPreview({ radius, ...props }) {
  const [value, setValue] = useState(radius)
  return <VisionRadiusStepper radius={value} onChange={setValue} {...props} />
}

function ActionPickerPreview({ selectedId, ...props }) {
  const [selected, setSelected] = useState(selectedId)
  return <ActionPicker selectedId={selected} onSelect={setSelected} {...props} />
}

function EditorPreview({ activeTool, ...props }) {
  const [tool, setTool] = useState(activeTool)
  return <MapEditorToolbar activeTool={tool} onSelect={setTool} onUndo={noop} onRedo={noop} {...props} />
}

function ZoomPreview({ zoom, ...props }) {
  const [index, setIndex] = useState(ZOOM_STEPS.indexOf(zoom))
  return (
    <MapZoomControl
      zoom={ZOOM_STEPS[index]}
      canZoomIn={index < ZOOM_STEPS.length - 1}
      canZoomOut={index > 0}
      onZoomIn={() => setIndex(index + 1)}
      onZoomOut={() => setIndex(index - 1)}
      {...props}
    />
  )
}

// A plane of glass gives the bare controls the surface they sit on in the HUD.
function OnPlane({ children }) {
  return <div className="ds-card ds-e1">{children}</div>
}

export const COMBAT_PREVIEWS = {
  "initiative-order": (props) => <InitiativeOrder onMove={noop} {...props} />,
  "action-economy": ActionEconomy,
  "movement-meter": (props) => <OnPlane><MovementMeter {...props} /></OnPlane>,
  "target-card": TargetCard,
  "action-picker": ActionPickerPreview,
  "combat-mode-toggle": (props) => <OnPlane><CombatModePreview {...props} /></OnPlane>,
  "vision-radius-stepper": (props) => <OnPlane><VisionPreview {...props} /></OnPlane>,
  "fog-legend": FogLegend,
  "map-editor-toolbar": EditorPreview,
  "map-zoom-control": (props) => <OnPlane><ZoomPreview {...props} /></OnPlane>,
  "reconnect-indicator": ReconnectIndicator,
}

import { useState } from "react"
import ActionEconomy from "../components/combat/ActionEconomy"
import ActionPicker from "../components/combat/ActionPicker"
import ActionToggles from "../components/combat/ActionToggles"
import CombatPanel from "../components/combat/CombatPanel"
import CreaturePanel from "../components/combat/CreaturePanel"
import PlayerCombatPanel from "../components/combat/PlayerCombatPanel"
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

// The combat panels stand in the right column of the table HUD.
function OnSide({ children }) {
  return (
    <div className="map-island map-island--hud">
      <div className="map-hud">
        <div className="map-hud__side">{children}</div>
      </div>
    </div>
  )
}

function CombatPanelPreview({ combat: initial, ...props }) {
  const [combat, setCombat] = useState(initial)
  return <OnSide><CombatPanel combat={combat} onCombat={setCombat} onError={noop} {...props} /></OnSide>
}

function ActionTogglesPreview({ actions: initial, ...props }) {
  const [actions, setActions] = useState(initial)
  const keys = { action_used: "action", bonus_action_used: "bonus_action", reaction_used: "reaction" }
  return <OnPlane><ActionToggles actions={actions} onChange={(field, used) => setActions({ ...actions, [keys[field]]: used })} {...props} /></OnPlane>
}

export const COMBAT_PREVIEWS = {
  "combat-panel": CombatPanelPreview,
  "creature-panel": (props) => <OnSide><CreaturePanel onSaved={noop} onRemoved={noop} onError={noop} {...props} /></OnSide>,
  "player-combat-panel": (props) => <OnSide><PlayerCombatPanel onMe={noop} onError={noop} {...props} /></OnSide>,
  "action-toggles": ActionTogglesPreview,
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

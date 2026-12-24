import { createElement, useEffect, useRef, useState } from "react"
import { createRoot } from "react-dom/client"
import DemoIsland from "../components/DemoIsland"
import MapCanvas from "../components/MapCanvas"
import MapGeneration from "../components/MapGeneration"
import { MapContextPanel, MapLegendPanel, MapSelectionPanel } from "../components/MapHud"
import MapEditorStage from "../components/MapEditorStage"
import MapIsland from "../components/MapIsland"
import MapPreview from "../components/MapPreview"
import MapPublication from "../components/MapPublication"
import MapSizeField from "../components/MapSizeField"
import MapTokenList from "../components/MapTokenList"
import PlanningCalendar from "../components/PlanningCalendar"
import PlanningCancelPopup from "../components/PlanningCancelPopup"
import PartyGuestsBlock from "../components/partyGuests/PartyGuestsBlock"
import PlanningIsland from "../components/PlanningIsland"
import PlanningNextSession from "../components/PlanningNextSession"
import PlanningSessionList from "../components/PlanningSessionList"
import Segmented from "../components/Segmented"
import TvModeBlock from "../components/TvModeBlock"
import TvScreen from "../components/TvScreen"
import PresenceResponse from "../components/presence/PresenceResponse"
import TvExpiryBanner from "../components/tv/TvExpiryBanner"
import TvHeader from "../components/tv/TvHeader"
import TvInitiativeBand from "../components/tv/TvInitiativeBand"
import TvRollBand from "../components/tv/TvRollBand"
import AdvantageSelector from "../components/dice/AdvantageSelector"
import DiceComposer from "../components/dice/DiceComposer"
import DicePopup from "../components/dice/DicePopup"
import DiceStyleEditor from "../components/dice/DiceStyleEditor"
import DiceTray3D from "../components/dice/DiceTray3D"
import PhysicalRollEntry from "../components/dice/PhysicalRollEntry"
import PlayerDiceKey from "../components/dice/PlayerDiceKey"
import RollHistory from "../components/dice/RollHistory"
import RollModifier from "../components/dice/RollModifier"
import RollReadout from "../components/dice/RollReadout"
import SoundToggle from "../components/dice/SoundToggle"
import { rollDouble } from "./diceDouble"
import { COMBAT_PREVIEWS } from "./combatPreviews"
import { buildCable, installFetch } from "./stubs"
import ZoneOverview from "./zones/ZoneOverview"
import ZonePlayground from "./zones/ZonePlayground"

const noop = () => {}

// Controlled wrapper: a preview keeps the state a real screen would hold.
function SegmentedPreview({ options, initial, label, ...props }) {
  const [value, setValue] = useState(initial)
  return (
    <>
      <span id="preview-segmented-label" className="ds-field__label">{label}</span>
      <Segmented labelledBy="preview-segmented-label" options={options} value={value} onChange={setValue} {...props} />
    </>
  )
}

function MapSizeFieldPreview({ initial, ...props }) {
  const [size, setSize] = useState(initial)
  return <MapSizeField size={size} onChange={setSize} {...props} />
}

function MapLegendPreview({ zoom, ...props }) {
  const [step, setStep] = useState(zoom)
  return <MapLegendPanel zoom={step} canZoomIn={step < 2} canZoomOut={step > 0.5} onZoomIn={() => setStep(step + 0.25)} onZoomOut={() => setStep(step - 0.25)} {...props} />
}

// The panels of the table sit on the scene, as on the real screen.
function HudStage({ children }) {
  return <div className="map-island map-island--hud"><div className="map-hud">{children}</div></div>
}

// Composer and advantage choice share their state, as in the popup.
function DiceControlsPreview({ initialCounts, initialMode, initialAdvType, withAdvantage, labels }) {
  const [counts, setCounts] = useState(initialCounts)
  const [mode, setMode] = useState(initialMode)
  const [advType, setAdvType] = useState(initialAdvType)
  return (
    <div className="ds-popup__body">
      <DiceComposer counts={counts} onChange={setCounts} mode={mode} advType={advType} labels={labels} />
      {withAdvantage && <AdvantageSelector counts={counts} mode={mode} advType={advType} onChange={(next) => { setMode(next.mode); setAdvType(next.advType) }} labels={labels} />}
    </div>
  )
}

function RollModifierPreview({ initial, ...props }) {
  const [value, setValue] = useState(initial)
  return <RollModifier value={value} onChange={setValue} {...props} />
}

// Tray with a button that throws the next roll of the list, as the popup does.
function DiceTrayPreview({ rolls, labels, ...props }) {
  const [index, setIndex] = useState(0)
  return (
    <div className="ds-popup__body">
      <DiceTray3D roll={rolls[index % rolls.length]} labels={labels} {...props} />
      <button type="button" className="ds-button ds-button--secondary" onClick={() => setIndex(index + 1)}>{labels.popup.roll}</button>
    </div>
  )
}

function PhysicalRollEntryPreview(props) {
  return <PhysicalRollEntry onSubmit={noop} {...props} />
}

// The popup answers its roll requests with the offline double of the server.
function DicePopupPreview({ roll, ...props }) {
  return <DicePopup onRoll={async (request) => rollDouble(request, roll)} {...props} />
}

// Presence answer with the state a real screen would hold; the count follows
// the choice the way the server's count would.
function PresenceResponsePreview({ initial, counts, ...props }) {
  const [current, setCurrent] = useState(initial)
  return <PresenceResponse current={current} counts={counts} onAnswer={setCurrent} {...props} />
}

// First enabled button of +root+ named +text+, waited for up to two seconds.
async function waitForButton(root, text) {
  for (let attempt = 0; attempt < 100; attempt += 1) {
    const found = [...(root?.querySelectorAll("button") ?? [])].find((button) => button.textContent === text && !button.disabled)
    if (found) return found
    await new Promise((resolve) => setTimeout(resolve, 20))
  }
  return null
}

// The real "Mode TV" block, driven through the controls the game master would
// press (+steps+: keys of its labels) so that a preview shows the state they
// lead to: link opened, copied, cut. The clipboard and the server are doubles.
function TvLinkPanelPreview({ steps = [], ...props }) {
  const root = useRef(null)
  useEffect(() => {
    let cancelled = false
    Object.defineProperty(navigator, "clipboard", { value: { writeText: async () => {} }, configurable: true })
    ;(async () => {
      for (const step of steps) {
        const button = await waitForButton(root.current, props.labels[step])
        if (cancelled || !button) return
        button.click()
      }
    })()
    return () => { cancelled = true }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [])
  return <div ref={root}><TvModeBlock {...props} /></div>
}

// Previewable components by the value of data-react-preview. A component whose
// props are not plain JSON (callbacks) is wrapped here, never edited.
export const PREVIEWS = {
  "demo-island": DemoIsland,
  "map-island": MapIsland,
  "map-canvas": (props) => <MapCanvas onDrop={noop} {...props} />,
  "map-editor-stage": MapEditorStage,
  "map-token-list": (props) => <MapTokenList onMove={noop} {...props} />,
  "map-context-panel": (props) => <HudStage><MapContextPanel {...props} /></HudStage>,
  "map-selection-panel": ({ tokens, ...props }) => (
    <HudStage>
      <MapSelectionPanel count={tokens.length} {...props}>
        <MapTokenList tokens={tokens} role={props.role} labels={props.labels} onMove={noop} />
      </MapSelectionPanel>
    </HudStage>
  ),
  "map-legend-panel": (props) => <HudStage><MapLegendPreview {...props} /></HudStage>,
  "map-generation": (props) => <MapGeneration onSaved={noop} {...props} />,
  "map-preview": MapPreview,
  "map-publication": MapPublication,
  "map-size-field": MapSizeFieldPreview,
  "segmented": SegmentedPreview,
  "planning-island": PlanningIsland,
  "planning-calendar": ({ today, ...props }) => <PlanningCalendar today={new Date(today)} onPrevious={noop} onNext={noop} {...props} />,
  "planning-next-session": PlanningNextSession,
  "planning-cancel-popup": (props) => <PlanningCancelPopup onKeep={noop} onCancelSession={noop} onClosed={noop} {...props} />,
  "planning-session-list": (props) => <PlanningSessionList answers={{}} onAnswered={noop} onCancelled={noop} announce={noop} {...props} />,
  "dice-controls": DiceControlsPreview,
  "dice-modifier": RollModifierPreview,
  "dice-readout": RollReadout,
  "dice-physical-entry": PhysicalRollEntryPreview,
  "dice-history": RollHistory,
  "dice-key": PlayerDiceKey,
  "dice-sound": SoundToggle,
  "dice-style-editor": DiceStyleEditor,
  "dice-tray": DiceTrayPreview,
  "dice-popup": DicePopupPreview,
  "party-guests": PartyGuestsBlock,
  "tv-mode": TvModeBlock,
  "tv-screen": TvScreen,
  "tv-header": TvHeader,
  "tv-initiative-band": TvInitiativeBand,
  "tv-roll-band": TvRollBand,
  "tv-expiry-banner": TvExpiryBanner,
  "tv-link-panel": TvLinkPanelPreview,
  "presence-response": PresenceResponsePreview,
  "zone-overview": ZoneOverview,
  "zone-playground": ZonePlayground,
  ...COMBAT_PREVIEWS,
}

// Props of a mount point: the JSON of the preview, plus a cable double (silent
// unless the preview scripts what the channel broadcasts): a component that
// subscribes never reaches a real socket.
function propsOf(element) {
  const props = JSON.parse(element.dataset.previewProps || "{}")
  const stub = JSON.parse(element.dataset.previewStub || "{}")
  props.createCable = buildCable(stub.cable ?? [])
  return { props, stub }
}

// Mounts every preview of the page. The network is cut first: whatever the
// preview does not script answers 404.
export function mountPreviews() {
  document.querySelectorAll("[data-react-preview]").forEach((element) => {
    const component = PREVIEWS[element.dataset.reactPreview]
    if (!component) return
    const { props, stub } = propsOf(element)
    installFetch(stub.routes)
    createRoot(element).render(createElement(component, props))
  })
}

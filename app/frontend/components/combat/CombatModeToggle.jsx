import Segmented from "../Segmented"

// Mode of the table, Exploration or Combat, as a segmented control. Shown by
// the HUD of the map; the server decides when combat can start. While it
// cannot, the Combat segment is off and +reason+ says why.
// With +readOnly+ the control only shows the mode the server reports (both
// segments off) and +reason+ says how it changes.
//   mode: "exploration" | "combat"   combatAvailable: false disables Combat
export default function CombatModeToggle({ mode, combatAvailable = false, reason, onChange, labels, idPrefix = "map-hud", readOnly = false }) {
  const noteId = `${idPrefix}-mode-note`
  const showNote = (readOnly || !combatAvailable) && Boolean(reason)
  return (
    <>
      <span id={`${idPrefix}-mode`} className="map-hud__label">
        {labels.mode}
      </span>
      <Segmented
        labelledBy={`${idPrefix}-mode`}
        describedBy={showNote ? noteId : undefined}
        options={[
          ["exploration", labels.exploration],
          ["combat", labels.combat],
        ]}
        value={mode}
        disabledValues={readOnly ? ["exploration", "combat"] : combatAvailable ? [] : ["combat"]}
        onChange={onChange}
      />
      {showNote && (
        <p id={noteId} className="map-hud__note">
          {reason}
        </p>
      )}
    </>
  )
}

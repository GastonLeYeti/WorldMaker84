import Icon from "./Icon"

const TOOLS = ["terrain", "wall", "city", "building", "start", "eraser"]

// Tools of the map editor: one real button per tool (aria-pressed for the
// active one), then undo and redo. Icon and word always together. The editor
// and the server own the changes; the toolbar only reports the choice.
export default function MapEditorToolbar({ activeTool, canUndo, canRedo, onSelect, onUndo, onRedo, labels }) {
  return (
    <div className="map-editor-toolbar ds-plane ds-e1" role="group" aria-label={labels.title}>
      <div className="map-editor-toolbar__tools" role="group" aria-label={labels.tools}>
        {TOOLS.map((tool) => (
          <button key={tool} type="button" className="map-editor-toolbar__tool" aria-pressed={tool === activeTool ? "true" : "false"} onClick={() => onSelect(tool)}>
            <Icon name={tool} />
            {labels[tool]}
          </button>
        ))}
      </div>
      <div className="map-editor-toolbar__history" role="group" aria-label={labels.history}>
        <button type="button" className="map-editor-toolbar__tool" disabled={!canUndo} onClick={onUndo}>
          <Icon name="undo" />
          {labels.undo}
        </button>
        <button type="button" className="map-editor-toolbar__tool" disabled={!canRedo} onClick={onRedo}>
          <Icon name="redo" />
          {labels.redo}
        </button>
      </div>
    </div>
  )
}

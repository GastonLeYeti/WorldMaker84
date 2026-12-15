import { useState } from "react"
import MapEditorToolbar from "./combat/MapEditorToolbar"
import MapCanvas from "./MapCanvas"
import { edit, redo, startHistory, undo } from "../lib/mapEditing"

// Editing stage of the map: the toolbar over the canvas. A press on a cell
// paints it with the active tool; undo and redo walk the history of the
// draft. The draft belongs to the page until it is handed to the server, which
// validates it: nothing here decides what a valid map is.
export default function MapEditorStage({ initialMap, tokens = [], cell, labels, initialTool = "terrain" }) {
  const [tool, setTool] = useState(initialTool)
  const [history, setHistory] = useState(() => startHistory(initialMap))
  return (
    <div className="map-editor-stage">
      <MapEditorToolbar
        activeTool={tool}
        canUndo={history.past.length > 0}
        canRedo={history.future.length > 0}
        onSelect={setTool}
        onUndo={() => setHistory(undo)}
        onRedo={() => setHistory(redo)}
        labels={labels}
      />
      <div className="map-editor-stage__canvas">
        <MapCanvas map={history.present} tokens={tokens} cell={cell} role="gm" onDrop={() => {}} onCellPress={(x, y) => setHistory((current) => edit(current, x, y, tool))} />
      </div>
    </div>
  )
}

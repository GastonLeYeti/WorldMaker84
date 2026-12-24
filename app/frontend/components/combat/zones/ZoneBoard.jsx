import MapCanvas from "../../MapCanvas"
import { cellsInRange, onMap } from "../../../lib/zoneShapes"
import { AttackMarks } from "./ZoneMarks"

// A piece of the real map with an area attack on it: the ground and the grid of
// the game canvas, then the marks of the attack. +zone+ is what resolveZone
// returns; without +showRange+ only the attack is drawn.
export default function ZoneBoard({ map, tokens, zone, side, origin, showRange = false, named = false }) {
  const visible = onMap(map)
  return (
    <div className="zone-board">
      <MapCanvas map={map} tokens={[]} cell={side} animated={false} />
      <svg className="zone-board__overlay" width={map.width * side} height={map.height * side} aria-hidden="true" focusable="false">
        <AttackMarks
          map={map}
          side={side}
          tokens={tokens}
          range={showRange ? cellsInRange(origin, zone.reach).filter(visible) : null}
          cells={zone.cells.filter(visible)}
          aim={visible(zone.aim) ? zone.aim : null}
          inRange={zone.inRange}
          named={named}
        />
      </svg>
    </div>
  )
}

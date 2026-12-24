import { createElement } from "react"
import { createRoot } from "react-dom/client"
import DemoIsland from "./components/DemoIsland"
import DiceIsland from "./components/DiceIsland"
import MapIsland from "./components/MapIsland"
import PartyGuestsBlock from "./components/partyGuests/PartyGuestsBlock"
import PlanningIsland from "./components/PlanningIsland"
import PlanningNextSession from "./components/PlanningNextSession"
import PresenceIsland from "./components/presence/PresenceIsland"
import TvModeBlock from "./components/TvModeBlock"
import TvScreen from "./components/TvScreen"

// Islands available to the pages, by the value of their data-island attribute.
const REGISTRY = { demo: DemoIsland, dice: DiceIsland, map: MapIsland, "next-session": PlanningNextSession, "party-guests": PartyGuestsBlock, planning: PlanningIsland, presence: PresenceIsland, "tv-mode": TvModeBlock, tv_screen: TvScreen }

// Roots currently mounted, by container element: guarantees one root per
// container however many times mountIslands runs (script load, turbo:load).
const mounted = new Map()

// Reads the props serialized by the view in data-island-props.
function readProps(element) {
  return JSON.parse(element.dataset.islandProps || "{}")
}

// Unmounts the islands whose container left the document (a turbo-frame
// navigation replaced it): their channel subscription must close.
function pruneDetached() {
  mounted.forEach((root, element) => {
    if (element.isConnected) return
    root.unmount()
    mounted.delete(element)
  })
}

// Mounts every island of the page that is not mounted yet.
export function mountIslands() {
  pruneDetached()
  document.querySelectorAll("[data-island]").forEach((element) => {
    const component = REGISTRY[element.dataset.island]
    if (!component || mounted.has(element)) return

    const root = createRoot(element)
    root.render(createElement(component, readProps(element)))
    mounted.set(element, root)
  })
}

// Unmounts every mounted island and forgets it.
export function unmountIslands() {
  mounted.forEach((root) => root.unmount())
  mounted.clear()
}


import { useState } from "react"
import { clampCell, directionTowards, gridDistance, rotate } from "../../../lib/zoneShapes"

export const ARROWS = { ArrowUp: [0, -1], ArrowDown: [0, 1], ArrowLeft: [-1, 0], ArrowRight: [1, 0] }
const TURNS = { ArrowUp: -1, ArrowLeft: -1, ArrowDown: 1, ArrowRight: 1 }

// Aimed cell and direction of an attack. The aim follows the pointer until it
// is fixed by a click, a tap or a key. +directional+: the shape is thrown from
// +origin+ towards a direction instead of being laid on a cell.
export function useAim({ origin, map, directional, initial }) {
  const [aim, setAim] = useState(initial.aim)
  const [direction, setDirection] = useState(initial.direction)
  const [fixed, setFixed] = useState(false)

  const moveAim = (cell) => setAim((previous) => (previous && gridDistance(previous, cell) === 0 ? previous : cell))
  const pointAt = (cell) => (directional ? setDirection(directionTowards(origin, cell) ?? direction) : moveAim(cell))
  // The same place pressed twice frees the aim; anywhere else moves it.
  const press = (cell) => {
    const same = directional ? directionTowards(origin, cell) === direction : gridDistance(aim, cell) === 0
    setFixed(!(fixed && same))
    pointAt(cell)
  }
  const pressKey = (key) => {
    if (directional) setDirection(rotate(direction, TURNS[key]))
    else moveAim(clampCell({ x: aim.x + ARROWS[key][0], y: aim.y + ARROWS[key][1] }, map))
    setFixed(true)
  }
  const face = (name) => {
    setDirection(name)
    setFixed(true)
  }
  const fixAt = (cell) => {
    moveAim(cell)
    setFixed(true)
  }
  // A new weapon: the aim starts from +cell+, free again.
  const reset = (cell, name) => {
    moveAim(cell)
    if (name) setDirection(name)
    setFixed(false)
  }
  // Nothing aimed any more, as before the first weapon.
  const clear = () => {
    setAim(initial.aim)
    setDirection(initial.direction)
    setFixed(false)
  }
  return { aim, direction, fixed, clear, toggleFixed: () => setFixed(!fixed), pointAt, press, pressKey, face, fixAt, reset }
}

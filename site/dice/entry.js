// Entry of the dice bundle of the public showcase: the application's own tray engine, mounted on a
// transparent canvas. The page loads it on demand, after the first paint.
import { createTrayEngine, hasWebGL } from "../../app/frontend/components/dice/diceTrayEngine.js"

export { hasWebGL }

// Mounts an engine on +canvas+; the canvas fires "dice:landed" when a throw rests.
export async function mountDice(canvas) {
  const engine = await createTrayEngine(canvas, {
    onLand: () => canvas.dispatchEvent(new Event("dice:landed")),
    onMove: () => {},
    soundOn: () => false,
  })
  new ResizeObserver(() => engine.refresh(false)).observe(canvas)
  return engine
}

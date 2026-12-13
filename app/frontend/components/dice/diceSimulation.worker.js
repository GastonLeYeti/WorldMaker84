import { simulateThrow } from "./diceSimulation"

// Web Worker entry: simulates a throw off the main thread so that the interface
// never freezes. Message in: { id, types, seed, force }. Message out: { id, record }.
self.onmessage = ({ data }) => {
  const record = simulateThrow(data.types, data.seed, data.force)
  const buffers = record.frames.map((f) => f.buffer)
  self.postMessage({ id: data.id, record }, buffers)
}

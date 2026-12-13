// Runs the physics of a throw in a Web Worker and resolves with the recording.
// Where workers do not exist (old engine, test environment), the same
// simulation runs on the calling thread, loaded on demand.
let worker = null
let nextId = 0
const pending = new Map()

// Starts (once) the dedicated worker; null when the platform has none.
function ensureWorker() {
  if (worker || typeof Worker === "undefined") return worker
  try {
    worker = new Worker(new URL("./diceSimulation.worker.js", import.meta.url), { type: "module" })
  } catch {
    return null
  }
  worker.onmessage = ({ data }) => {
    pending.get(data.id)?.resolve(data.record)
    pending.delete(data.id)
  }
  worker.onerror = () => {
    pending.forEach(({ reject }) => reject(new Error("dice worker failed")))
    pending.clear()
    worker = null
  }
  return worker
}

// Ends the worker (the tray closes): in-flight simulations are rejected and the
// next throw starts a fresh worker.
export function terminateWorker() {
  worker?.terminate()
  worker = null
  pending.forEach(({ reject }) => reject(new Error("dice worker terminated")))
  pending.clear()
}

// Simulates the throw of +types+ from +seed+; always asynchronous.
export function simulateInWorker(types, seed, force = 1) {
  const active = ensureWorker()
  if (!active) return import("./diceSimulation").then((m) => m.simulateThrow(types, seed, force))
  const id = nextId++
  return new Promise((resolve, reject) => {
    pending.set(id, { resolve, reject })
    active.postMessage({ id, types, seed, force })
  })
}

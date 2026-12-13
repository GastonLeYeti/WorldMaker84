import { afterEach, describe, expect, it, vi } from "vitest"

// A fake Worker that answers every message with a minimal record.
function installFakeWorker() {
  const instances = []
  class FakeWorker {
    constructor() { this.terminate = vi.fn(); instances.push(this) }
    postMessage(data) { this.last = data }
    reply(record) { this.onmessage({ data: { id: this.last.id, record } }) }
  }
  vi.stubGlobal("Worker", FakeWorker)
  return instances
}

describe("simulateInWorker worker lifecycle", () => {
  afterEach(() => { vi.unstubAllGlobals(); vi.resetModules() })

  it("terminates the worker, rejects what is pending, and starts a fresh one for the next throw", async () => {
    vi.resetModules()
    const instances = installFakeWorker()
    const { simulateInWorker, terminateWorker } = await import("./simulateInWorker")

    const first = simulateInWorker(["d20"], 1)
    const rejected = expect(first).rejects.toThrow("terminated")
    terminateWorker()
    await rejected
    expect(instances[0].terminate).toHaveBeenCalledTimes(1)

    const second = simulateInWorker(["d20"], 2)
    expect(instances).toHaveLength(2)
    instances[1].reply({ steps: 1 })
    await expect(second).resolves.toEqual({ steps: 1 })
  })

  it("does nothing when no worker was started", async () => {
    vi.resetModules()
    const { terminateWorker } = await import("./simulateInWorker")
    expect(() => terminateWorker()).not.toThrow()
  })
})

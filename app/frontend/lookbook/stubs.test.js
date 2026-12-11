import { afterEach, describe, expect, it, vi } from "vitest"
import { buildCable, installFetch } from "./stubs"

const realFetch = window.fetch

afterEach(() => {
  window.fetch = realFetch
  vi.useRealTimers()
})

describe("buildCable", () => {
  it("confirms the subscription, then delivers the scripted messages", () => {
    vi.useFakeTimers()
    const handlers = { connected: vi.fn(), received: vi.fn() }
    buildCable([{ event: "a" }, { event: "b" }])().subscriptions.create({ channel: "X" }, handlers)

    expect(handlers.received).not.toHaveBeenCalled()
    vi.runAllTimers()

    expect(handlers.connected).toHaveBeenCalledTimes(1)
    expect(handlers.received.mock.calls.map(([message]) => message.event)).toEqual(["a", "b"])
  })

  it("delivers nothing once the subscription is closed", () => {
    vi.useFakeTimers()
    const handlers = { received: vi.fn() }
    const subscription = buildCable([{ event: "a" }])().subscriptions.create({}, handlers)
    subscription.unsubscribe()
    vi.runAllTimers()

    expect(handlers.received).not.toHaveBeenCalled()
  })

  it("never rejects nor disconnects the subscription by itself", () => {
    vi.useFakeTimers()
    const handlers = { rejected: vi.fn(), disconnected: vi.fn() }
    buildCable([{ event: "a" }])().subscriptions.create({}, handlers)
    vi.runAllTimers()

    expect(handlers.rejected).not.toHaveBeenCalled()
    expect(handlers.disconnected).not.toHaveBeenCalled()
  })
})

describe("installFetch", () => {
  it("answers the scripted route, ignoring the query string", async () => {
    installFetch([{ path: "/planning/sessions", status: 200, body: { sessions: [1] } }])
    const response = await window.fetch("/planning/sessions?month=2026-12")

    expect(response.ok).toBe(true)
    expect(await response.json()).toEqual({ sessions: [1] })
  })

  it("tells the methods apart", async () => {
    installFetch([{ path: "/x", method: "POST", status: 201, body: {} }])

    expect((await window.fetch("/x", { method: "POST" })).status).toBe(201)
    expect((await window.fetch("/x")).status).toBe(404)
  })

  it("answers 404 to anything that is not scripted: no network", async () => {
    installFetch()

    expect((await window.fetch("/anything")).status).toBe(404)
  })

  it("never answers a pending route", async () => {
    installFetch([{ path: "/slow", pending: true }])
    const settled = vi.fn()
    window.fetch("/slow").then(settled)
    await new Promise((resolve) => setTimeout(resolve, 20))

    expect(settled).not.toHaveBeenCalled()
  })
})

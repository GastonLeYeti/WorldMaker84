import { act, render, screen } from "@testing-library/react"
import { describe, expect, it, vi } from "vitest"
import DemoIsland from "./DemoIsland"

const labels = {
  canvas_label: "Demo canvas",
  status: { connecting: "Connecting", connected: "Connected", disconnected: "Disconnected" },
  last_message: "Last message: %{message}",
}

// A cable consumer double that records the subscription callbacks.
function fakeCable() {
  const callbacks = {}
  const consumer = {
    subscriptions: { create: vi.fn((_channel, handlers) => Object.assign(callbacks, handlers)) },
    disconnect: vi.fn(),
  }
  return { consumer, callbacks, createCable: () => consumer }
}

describe("DemoIsland", () => {
  it("draws a react-konva canvas", () => {
    const { createCable } = fakeCable()

    const { container } = render(<DemoIsland labels={labels} createCable={createCable} />)

    expect(container.querySelectorAll("canvas")).toHaveLength(1)
  })

  it("subscribes to the demo channel and shows the connection status", () => {
    const { consumer, callbacks, createCable } = fakeCable()

    render(<DemoIsland labels={labels} createCable={createCable} />)
    expect(consumer.subscriptions.create).toHaveBeenCalledWith("DemoChannel", expect.any(Object))
    expect(screen.getByRole("status").textContent).toBe("Connecting")

    act(() => callbacks.connected())

    expect(screen.getByRole("status").textContent).toBe("Connected")
  })

  it("shows the message pushed by the server", () => {
    const { callbacks, createCable } = fakeCable()
    render(<DemoIsland labels={labels} createCable={createCable} />)

    act(() => callbacks.received({ message: "hello" }))

    expect(screen.getByText("Last message: hello")).toBeTruthy()
  })

  it("closes the cable connection when unmounted", () => {
    const { consumer, createCable } = fakeCable()
    const { unmount } = render(<DemoIsland labels={labels} createCable={createCable} />)

    unmount()

    expect(consumer.disconnect).toHaveBeenCalled()
  })
})

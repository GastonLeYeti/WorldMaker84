import { act, render, screen } from "@testing-library/react"
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest"
import { labels } from "./labels.fixture"
import ReconnectIndicator from "./ReconnectIndicator"

beforeEach(() => vi.useFakeTimers())
afterEach(() => vi.useRealTimers())

describe("ReconnectIndicator", () => {
  it("stays silent during the first second without a connection", () => {
    render(<ReconnectIndicator connected={false} labels={labels.reconnect} />)
    act(() => vi.advanceTimersByTime(999))
    expect(screen.queryByText("Reconnexion…")).toBeNull()
  })

  it("appears past one second, in a status region", () => {
    render(<ReconnectIndicator connected={false} labels={labels.reconnect} />)
    act(() => vi.advanceTimersByTime(1000))
    expect(screen.getByRole("status").textContent).toBe("Reconnexion…")
  })

  it("disappears as soon as the connection is back", () => {
    const { rerender } = render(<ReconnectIndicator connected={false} labels={labels.reconnect} />)
    act(() => vi.advanceTimersByTime(1500))
    rerender(<ReconnectIndicator connected labels={labels.reconnect} />)
    expect(screen.queryByText("Reconnexion…")).toBeNull()
  })

  it("does not flash on a reconnection shorter than the delay", () => {
    const { rerender } = render(<ReconnectIndicator connected labels={labels.reconnect} />)
    rerender(<ReconnectIndicator connected={false} labels={labels.reconnect} />)
    act(() => vi.advanceTimersByTime(600))
    rerender(<ReconnectIndicator connected labels={labels.reconnect} />)
    act(() => vi.advanceTimersByTime(1000))
    expect(screen.queryByText("Reconnexion…")).toBeNull()
  })
})

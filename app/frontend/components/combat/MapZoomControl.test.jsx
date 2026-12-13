import { fireEvent, render, screen } from "@testing-library/react"
import { describe, expect, it, vi } from "vitest"
import { labels } from "./labels.fixture"
import MapZoomControl from "./MapZoomControl"

const L = labels.map_zoom
const props = { canZoomIn: true, canZoomOut: true, onZoomIn: () => {}, onZoomOut: () => {}, labels: L }

describe("MapZoomControl", () => {
  it("shows the zoom as a percentage and asks for a step in or out", () => {
    const onZoomIn = vi.fn()
    const onZoomOut = vi.fn()
    render(<MapZoomControl zoom={1} {...props} onZoomIn={onZoomIn} onZoomOut={onZoomOut} />)
    expect(screen.getByText("100 %")).toBeTruthy()
    fireEvent.click(screen.getByRole("button", { name: "Agrandir la carte" }))
    fireEvent.click(screen.getByRole("button", { name: "Réduire la carte" }))
    expect(onZoomIn).toHaveBeenCalledTimes(1)
    expect(onZoomOut).toHaveBeenCalledTimes(1)
  })

  it("disables zooming out at 50 %", () => {
    render(<MapZoomControl zoom={0.5} {...props} canZoomOut={false} />)
    expect(screen.getByText("50 %")).toBeTruthy()
    expect(screen.getByRole("button", { name: "Réduire la carte" }).disabled).toBe(true)
  })

  it("disables zooming in at 200 %", () => {
    render(<MapZoomControl zoom={2} {...props} canZoomIn={false} />)
    expect(screen.getByText("200 %")).toBeTruthy()
    expect(screen.getByRole("button", { name: "Agrandir la carte" }).disabled).toBe(true)
  })
})

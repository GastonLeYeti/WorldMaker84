import { render, screen } from "@testing-library/react"
import { describe, expect, it } from "vitest"
import MovementMeter from "./MovementMeter"
import { labels } from "./labels.fixture"

describe("MovementMeter", () => {
  it("shows the cells left out of the total the server gives", () => {
    render(<MovementMeter remaining={2} total={6} labels={labels.movement_meter} />)
    expect(screen.getByText("2 / 6 cases")).toBeTruthy()
    const meter = screen.getByRole("meter", { name: "Déplacement : 2 / 6 cases" })
    expect(meter.getAttribute("max")).toBe("6")
    expect(screen.queryByText("Déplacement épuisé")).toBeNull()
  })

  it("writes the exhausted state", () => {
    render(<MovementMeter remaining={0} total={6} labels={labels.movement_meter} />)
    expect(screen.getByText("0 / 6 cases")).toBeTruthy()
    expect(screen.getByText("Déplacement épuisé")).toBeTruthy()
  })
})

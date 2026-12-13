import { fireEvent, render, screen } from "@testing-library/react"
import { describe, expect, it, vi } from "vitest"
import { labels } from "./labels.fixture"
import VisionRadiusStepper from "./VisionRadiusStepper"

const L = labels.vision_radius

describe("VisionRadiusStepper", () => {
  it("shows the radius and asks for one cell more or less", () => {
    const onChange = vi.fn()
    render(<VisionRadiusStepper radius={4} onChange={onChange} labels={L} />)
    expect(screen.getByText("4 cases")).toBeTruthy()
    fireEvent.click(screen.getByRole("button", { name: "Augmenter le rayon de vision" }))
    fireEvent.click(screen.getByRole("button", { name: "Réduire le rayon de vision" }))
    expect(onChange.mock.calls).toEqual([[5], [3]])
    expect(screen.queryByText("Forcé par le MJ")).toBeNull()
  })

  it("marks a radius forced by the game master and keeps the computed one written", () => {
    render(<VisionRadiusStepper radius={6} computed={4} forced onChange={() => {}} labels={L} />)
    expect(screen.getByText("Forcé par le MJ")).toBeTruthy()
    expect(screen.getByText("Calculé : 4 cases")).toBeTruthy()
  })

  it("stops at the minimum of one cell", () => {
    render(<VisionRadiusStepper radius={1} onChange={() => {}} labels={L} />)
    expect(screen.getByText("1 case")).toBeTruthy()
    expect(screen.getByRole("button", { name: "Réduire le rayon de vision" }).disabled).toBe(true)
    expect(screen.getByText("Minimum : 1 case")).toBeTruthy()
  })

  it("takes another minimum", () => {
    render(<VisionRadiusStepper radius={2} min={2} onChange={() => {}} labels={L} />)
    expect(screen.getByRole("button", { name: "Réduire le rayon de vision" }).disabled).toBe(true)
  })
})

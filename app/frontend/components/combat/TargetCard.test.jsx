import { render, screen } from "@testing-library/react"
import { describe, expect, it } from "vitest"
import { labels } from "./labels.fixture"
import TargetCard from "./TargetCard"

const target = { name: "Goule", kind: "hostile", distance: 4, mode: "targeted", visible: true }

describe("TargetCard", () => {
  it("shows the name, the kind of range and the distance in cells", () => {
    render(<TargetCard target={target} labels={labels.target_card} />)
    expect(screen.getByRole("heading", { name: "Goule" })).toBeTruthy()
    expect(screen.getByText("Ciblée")).toBeTruthy()
    expect(screen.getByText("à 4 cases")).toBeTruthy()
    expect(screen.queryByText("Hors de vue")).toBeNull()
  })

  it("uses the singular for one cell and names an area target", () => {
    render(<TargetCard target={{ ...target, distance: 1, mode: "area" }} labels={labels.target_card} />)
    expect(screen.getByText("à 1 case")).toBeTruthy()
    expect(screen.getByText("Zone")).toBeTruthy()
  })

  it("writes that a target is out of sight", () => {
    render(<TargetCard target={{ ...target, visible: false }} labels={labels.target_card} />)
    expect(screen.getByText("Hors de vue")).toBeTruthy()
  })

  it("shows defence and hit points only when the server sends them", () => {
    const { rerender } = render(<TargetCard target={target} labels={labels.target_card} />)
    expect(screen.queryByText(/Défense/)).toBeNull()
    rerender(<TargetCard target={{ ...target, defense: 14, hp: { current: 9, max: 18 } }} labels={labels.target_card} selected />)
    expect(screen.getByText("Défense 14")).toBeTruthy()
    expect(screen.getByText("PV 9 / 18")).toBeTruthy()
    expect(screen.getByText("Cible choisie")).toBeTruthy()
  })

  it("carries the secret badge, named in full, for a hidden target", () => {
    const { container } = render(<TargetCard target={{ ...target, secret: true }} labels={labels.target_card} secretLabels={labels.secret_badge} />)
    expect(container.querySelector(".ds-secret-badge").textContent).toContain("Secret, visible du MJ seulement")
    expect(container.querySelector(".ds-pawn--secret")).not.toBeNull()
  })
})

import { render, screen } from "@testing-library/react"
import { describe, expect, it } from "vitest"
import FogLegend from "./FogLegend"
import { labels } from "./labels.fixture"

describe("FogLegend", () => {
  it("names the three states of the fog for a player", () => {
    render(<FogLegend role="player" labels={labels.fog_legend} />)
    expect(screen.getAllByRole("listitem").map((item) => item.textContent)).toEqual(["Visible", "Déjà vu", "Jamais vu"])
  })

  it("tells the game master there is no fog instead of listing states", () => {
    render(<FogLegend role="gm" labels={labels.fog_legend} />)
    expect(screen.queryByRole("listitem")).toBeNull()
    expect(screen.getByText("Le MJ voit toute la carte, sans brouillard.")).toBeTruthy()
  })
})

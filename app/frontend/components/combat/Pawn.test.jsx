import { render } from "@testing-library/react"
import { describe, expect, it } from "vitest"
import Pawn from "./Pawn"

describe("Pawn", () => {
  it("draws a disc, a diamond and a hexagon by kind, with the initial", () => {
    const player = render(<Pawn kind="player" initial="nessa" />).container
    expect(player.querySelector("circle")).not.toBeNull()
    expect(player.querySelector("text").textContent).toBe("N")
    expect(render(<Pawn kind="npc" initial="o" />).container.querySelector("polygon").getAttribute("points").split(" ")).toHaveLength(4)
    expect(render(<Pawn kind="hostile" initial="g" />).container.querySelector("polygon").getAttribute("points").split(" ")).toHaveLength(6)
  })

  it("is decorative unless named, and carries its state class", () => {
    const decorative = render(<Pawn state="offline" />).container.querySelector("svg")
    expect(decorative.getAttribute("aria-hidden")).toBe("true")
    expect(decorative.classList.contains("ds-pawn--offline")).toBe(true)
    expect(render(<Pawn label="Nessa" />).getByRole("img", { name: "Nessa" })).toBeTruthy()
  })
})

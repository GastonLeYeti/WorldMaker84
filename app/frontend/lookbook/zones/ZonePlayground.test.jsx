import { fireEvent, render, screen } from "@testing-library/react"
import { describe, expect, it } from "vitest"
import ZonePlayground from "./ZonePlayground"

const shape = (name) => ({ name, unit: "Taille", size: "Taille" })
const labels = {
  board: "Carte", shape: "Forme", direction: "Orientation", no_direction: "Aucune", outcome: "Effet", title: "Essai", nobody: "Personne",
  shapes: { cell: shape("Case"), cross: shape("Croix"), circle: shape("Cercle"), line: shape("Ligne"), cone: shape("Cône"), ring: shape("Anneau") },
  directions: { n: "Haut", ne: "Haut droite", e: "Droite", se: "Bas droite", s: "Bas", sw: "Bas gauche", w: "Gauche", nw: "Haut gauche" },
  in_range: "À portée", out_of_range: "Hors de portée", distance: "Visée à %{count}", own_range: "Portée %{count}", touched_cells: "%{count} touchées",
  touched_pawns: "Pions : %{count}", aimed_cell: "Case %{column}, %{row}", touched_names: "Touchés : %{names}",
  relations: { self: "Vous", ally: "Allié", foe: "Hostile" }, legend: { title: "Légende" },
}
const map = { width: 8, height: 5, cells: Array.from({ length: 5 }, () => Array(8).fill("empty")) }
const tokens = [
  { id: 1, name: "Nessa", kind: "player", x: 1, y: 2, mine: true },
  { id: 2, name: "Goule", kind: "hostile", x: 4, y: 2, mine: false },
]

function renderPlayground() {
  render(<ZonePlayground map={map} tokens={tokens} range={3} initial={{ shape: "cell", aim: { x: 3, y: 2 }, direction: "e" }} labels={labels} />)
  return screen.getByRole("application", { name: "Carte" })
}

describe("ZonePlayground", () => {
  it("aims with the arrow keys and announces the cell, the verdict and the pawns", () => {
    const board = renderPlayground()
    fireEvent.keyDown(board, { key: "ArrowRight" })
    expect(screen.getByRole("status").textContent).toBe("Case 5, 3. À portée. 1 touchées. Touchés : Goule")
    fireEvent.keyDown(board, { key: "ArrowRight" })
    expect(screen.getByRole("status").textContent).toBe("Case 6, 3. Hors de portée. Personne")
  })

  it("turns a shape that starts from the attacker with the same keys", () => {
    const board = renderPlayground()
    fireEvent.click(screen.getByRole("button", { name: "Ligne" }))
    fireEvent.keyDown(board, { key: "ArrowRight" })
    expect(screen.getByRole("button", { name: "Bas droite" }).getAttribute("aria-pressed")).toBe("true")
  })
})

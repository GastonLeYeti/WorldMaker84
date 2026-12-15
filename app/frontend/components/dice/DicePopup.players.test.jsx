import { render, screen } from "@testing-library/react"
import { beforeEach, describe, expect, it } from "vitest"
import DicePopup from "./DicePopup"
import { labels } from "./diceTestKit"

describe("DicePopup players key", () => {
  beforeEach(() => {
    HTMLDialogElement.prototype.showModal = function showModal() { this.setAttribute("open", "") }
    HTMLDialogElement.prototype.close = function close() { this.removeAttribute("open") }
  })

  it("shows no players section without players", () => {
    render(<DicePopup labels={labels} onRoll={() => Promise.resolve({})} startOpen />)
    expect(screen.queryByText("Dés des joueurs")).toBeNull()
    expect(screen.queryByText("Aucun joueur dans la partie.")).toBeNull()
  })

  it("shows the section when players are given", () => {
    const players = [{ id: 1, name: "Maëlle", color: "accent", finish: "mat", online: true, you: true }]
    render(<DicePopup labels={labels} onRoll={() => Promise.resolve({})} players={players} startOpen />)
    expect(screen.getByText("Dés des joueurs")).toBeTruthy()
  })
})

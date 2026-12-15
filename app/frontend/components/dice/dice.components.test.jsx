import { fireEvent, render, screen, within } from "@testing-library/react"
import { describe, expect, it, vi } from "vitest"
import AdvantageSelector from "./AdvantageSelector"
import DiceComposer from "./DiceComposer"
import PhysicalRollEntry from "./PhysicalRollEntry"
import PlayerDiceKey from "./PlayerDiceKey"
import RollHistory from "./RollHistory"
import RollModifier from "./RollModifier"
import RollReadout from "./RollReadout"
import { die, labels, result } from "./diceTestKit"

describe("DiceComposer", () => {
  it("adds and removes dice and writes the formula", () => {
    const onChange = vi.fn()
    render(<DiceComposer counts={{ d20: 1, d6: 2 }} modifier={2} onChange={onChange} labels={labels} />)
    expect(screen.getByRole("status").textContent).toBe("Formule : 1d20 + 2d6 + 2")
    fireEvent.click(screen.getByRole("button", { name: "Ajouter un d8" }))
    expect(onChange).toHaveBeenCalledWith({ d20: 1, d6: 2, d8: 1 })
    fireEvent.click(screen.getByRole("button", { name: "Retirer un d6" }))
    expect(onChange).toHaveBeenLastCalledWith({ d20: 1, d6: 1 })
  })

  it("stops adding at 10 dice and says why", () => {
    render(<DiceComposer counts={{ d6: 10 }} onChange={() => {}} labels={labels} />)
    screen.getAllByRole("button", { name: /^Ajouter/ }).forEach((button) => expect(button.disabled).toBe(true))
    expect(screen.getByText(/10 sur 10 dés/).textContent).toContain("10 dés au plus")
  })

  it("counts the second roll of an advantage in the ceiling", () => {
    render(<DiceComposer counts={{ d20: 1, d6: 8 }} mode="advantage" advType="d20" onChange={() => {}} labels={labels} />)
    expect(screen.getByText(/10 sur 10 dés/)).toBeTruthy()
    expect(screen.getByRole("button", { name: "Ajouter un d4" }).disabled).toBe(true)
  })

  it("invites to add a die when empty", () => {
    render(<DiceComposer counts={{}} onChange={() => {}} labels={labels} />)
    expect(screen.getByRole("status").textContent).toContain("Aucun dé")
    expect(screen.getByRole("button", { name: "Retirer un d20" }).disabled).toBe(true)
  })
})

describe("AdvantageSelector", () => {
  const modeGroup = () => screen.getByRole("group", { name: "Avantage ou désavantage" })

  it("hides the die type in normal mode", () => {
    render(<AdvantageSelector counts={{ d20: 1, d6: 2 }} mode="normal" advType="d20" onChange={() => {}} labels={labels} />)
    expect(screen.queryByRole("group", { name: "Appliquer à" })).toBeNull()
    expect(within(modeGroup()).getByRole("button", { name: "Normal" }).getAttribute("aria-pressed")).toBe("true")
  })

  it("shows the types and disables those without a die", () => {
    render(<AdvantageSelector counts={{ d20: 1, d6: 2 }} mode="advantage" advType="d6" onChange={() => {}} labels={labels} />)
    const types = screen.getByRole("group", { name: "Appliquer à" })
    expect(within(types).getByRole("button", { name: "d6" }).getAttribute("aria-pressed")).toBe("true")
    expect(within(types).getByRole("button", { name: "d8" }).disabled).toBe(true)
    expect(within(types).getByRole("button", { name: "d20" }).disabled).toBe(false)
    expect(screen.getByText(/Un d6 est lancé deux fois : le meilleur/)).toBeTruthy()
  })

  it("reports the chosen mode and type", () => {
    const onChange = vi.fn()
    render(<AdvantageSelector counts={{ d20: 1, d6: 2 }} mode="normal" advType="d20" onChange={onChange} labels={labels} />)
    fireEvent.click(within(modeGroup()).getByRole("button", { name: "Désavantage" }))
    expect(onChange).toHaveBeenCalledWith({ mode: "disadvantage", advType: "d20" })
  })

  it("disables advantage without dice and without room", () => {
    const { rerender } = render(<AdvantageSelector counts={{}} mode="normal" advType="d20" onChange={() => {}} labels={labels} />)
    expect(within(modeGroup()).getByRole("button", { name: "Avantage" }).disabled).toBe(true)
    expect(screen.getByText("Ajoutez d'abord un dé.")).toBeTruthy()
    rerender(<AdvantageSelector counts={{ d6: 10 }} mode="normal" advType="d20" onChange={() => {}} labels={labels} />)
    expect(within(modeGroup()).getByRole("button", { name: "Désavantage" }).disabled).toBe(true)
    expect(screen.getByText(/Plus de place/)).toBeTruthy()
  })
})

describe("RollModifier", () => {
  it("shows a signed value and steps it", () => {
    const onChange = vi.fn()
    render(<RollModifier value={-1} onChange={onChange} labels={labels} />)
    expect(screen.getByText("−1")).toBeTruthy()
    fireEvent.click(screen.getByRole("button", { name: "Augmenter le modificateur" }))
    expect(onChange).toHaveBeenCalledWith(0)
  })

  it("stops at its bounds", () => {
    render(<RollModifier value={5} max={5} onChange={() => {}} labels={labels} />)
    expect(screen.getByRole("button", { name: "Augmenter le modificateur" }).disabled).toBe(true)
  })
})

describe("RollReadout", () => {
  const advantage = result([die("d20", 17), die("d20", 6, true), die("d6", 4)], { modifier: 2, total: 23, mode: "advantage" })

  it("writes the total and the formula with the discarded die struck", () => {
    const { container } = render(<RollReadout result={advantage} labels={labels} />)
    expect(container.querySelector(".dice-readout__figure").textContent).toBe("23")
    const struck = container.querySelector("s")
    expect(struck.textContent).toContain("6")
    expect(container.querySelector(".dice-readout__formula").textContent).toContain("1d20 (17, 6")
    expect(screen.getByText(/Avantage · d20/)).toBeTruthy()
  })

  it("writes a natural critical in full, success and failure", () => {
    const { rerender } = render(<RollReadout result={result([die("d20", 20)], { total: 20, critical: "success" })} labels={labels} />)
    expect(screen.getByText("Réussite critique")).toBeTruthy()
    rerender(<RollReadout result={result([die("d20", 1)], { total: 1, critical: "failure" })} labels={labels} />)
    expect(screen.getByText("Échec critique")).toBeTruthy()
    rerender(<RollReadout result={result([die("d20", 12)], { total: 12 })} labels={labels} />)
    expect(screen.queryByText(/critique/)).toBeNull()
  })

  it("shows hit or miss only when the Defense is supplied", () => {
    const base = result([die("d20", 15)], { total: 17, verdict: "hit" })
    const { rerender } = render(<RollReadout result={base} labels={labels} />)
    expect(screen.queryByText(/Touché/)).toBeNull()
    rerender(<RollReadout result={{ ...base, defense: 14 }} labels={labels} />)
    expect(screen.getByText("Touché · Défense 14")).toBeTruthy()
    rerender(<RollReadout result={{ ...base, defense: 20, verdict: "miss" }} labels={labels} />)
    expect(screen.getByText("Raté · Défense 20")).toBeTruthy()
  })

  it("says what is coming when nothing was rolled", () => {
    render(<RollReadout result={null} labels={labels} />)
    expect(screen.getByText(/s'affichera ici/)).toBeTruthy()
  })
})

describe("PhysicalRollEntry", () => {
  it("submits one value per die", () => {
    const onSubmit = vi.fn()
    render(<PhysicalRollEntry types={["d20", "d6"]} onSubmit={onSubmit} labels={labels} />)
    fireEvent.change(screen.getByLabelText("Résultats de vos dés"), { target: { value: "15, 4" } })
    fireEvent.click(screen.getByRole("button", { name: "Enregistrer le lancer" }))
    expect(onSubmit).toHaveBeenCalledWith([15, 4])
  })

  it("refuses a value out of range with an alert", () => {
    const onSubmit = vi.fn()
    render(<PhysicalRollEntry types={["d20", "d6"]} onSubmit={onSubmit} labels={labels} />)
    fireEvent.change(screen.getByLabelText("Résultats de vos dés"), { target: { value: "15, 9" } })
    fireEvent.click(screen.getByRole("button", { name: "Enregistrer le lancer" }))
    expect(onSubmit).not.toHaveBeenCalled()
    expect(screen.getByRole("alert").textContent).toBe("La valeur 2 va sur un d6 : entre 1 et 6.")
  })

  it("refuses more than 10 dice", () => {
    const onSubmit = vi.fn()
    render(<PhysicalRollEntry types={Array(11).fill("d6")} onSubmit={onSubmit} labels={labels} />)
    expect(screen.getByRole("alert").textContent).toBe("Un lancer compte 10 dés au plus.")
    expect(screen.getByRole("button", { name: "Enregistrer le lancer" }).disabled).toBe(true)
    fireEvent.change(screen.getByLabelText("Résultats de vos dés"), { target: { value: "1 1 1 1 1 1 1 1 1 1 1" } })
    fireEvent.submit(screen.getByRole("button", { name: "Enregistrer le lancer" }).closest("form"))
    expect(onSubmit).not.toHaveBeenCalled()
  })
})

describe("RollHistory", () => {
  const entries = [{ id: "a", who: "Oren", kind: "virtual", result: result([die("d20", 13)], { modifier: 2, total: 15 }) }]

  it("lists who, what, formula and total", () => {
    render(<RollHistory entries={entries} labels={labels} />)
    const row = screen.getByRole("listitem")
    expect(row.textContent).toContain("Oren")
    expect(row.textContent).toContain("Lancer virtuel")
    expect(row.textContent).toContain("1d20 (13) + 2")
    expect(row.textContent).toContain("15")
  })

  it("takes the large print of the TV screen", () => {
    const { container } = render(<RollHistory entries={entries} labels={labels} size="tv" />)
    expect(container.querySelector(".dice-history--tv")).not.toBeNull()
  })

  it("writes no verdict by default, even when the result carries one", () => {
    const attack = [{ id: "b", who: "Maëlle", kind: "virtual", result: { ...entries[0].result, defense: 14, verdict: "hit" } }]
    const { container } = render(<RollHistory entries={attack} labels={labels} />)
    expect(container.querySelector(".dice-history__verdict")).toBeNull()
  })

  it("writes the verdict and the Defense of an attack on request", () => {
    const attack = [{ id: "b", who: "Maëlle", kind: "virtual", result: { ...entries[0].result, defense: 14, verdict: "hit" } }]
    const { container } = render(<RollHistory entries={attack} labels={labels} showVerdict />)
    expect(container.querySelector(".dice-history__verdict").textContent).toBe("Touché · Défense 14")
    const plain = render(<RollHistory entries={entries} labels={labels} showVerdict />)
    expect(plain.container.querySelector(".dice-history__verdict")).toBeNull()
  })

  it("says it is empty", () => {
    render(<RollHistory entries={[]} labels={labels} />)
    expect(screen.getByText(/Aucun lancer/)).toBeTruthy()
  })
})

describe("PlayerDiceKey", () => {
  it("names each player's colour and finish, never the colour alone", () => {
    const players = [
      { id: 1, name: "Maëlle", color: "accent", finish: "mat", you: true },
      { id: 2, name: "Oren", color: "forest", finish: "verre", online: false },
    ]
    render(<PlayerDiceKey players={players} labels={labels} />)
    const [me, other] = screen.getAllByRole("listitem")
    expect(me.textContent).toContain("Maëlle (vous)")
    expect(me.textContent).toContain("Magenta, mat")
    expect(other.textContent).toContain("Oren · hors ligne")
    expect(other.textContent).toContain("Vert forêt, verre")
    expect(other.querySelector("[data-finish='verre']")).not.toBeNull()
  })
})

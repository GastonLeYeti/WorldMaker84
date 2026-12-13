import { readFileSync } from "node:fs"
import { join } from "node:path"
import { act, fireEvent, render, screen } from "@testing-library/react"
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest"
import DicePopup from "./DicePopup"
import DiceStyleEditor from "./DiceStyleEditor"
import DiceTray3D from "./DiceTray3D"
import SoundToggle from "./SoundToggle"
import { simulateInWorker } from "./simulateInWorker"
import { die, labels, result } from "./diceTestKit"

const roll = { id: "r1", seed: 7, dice: [die("d20", 17), die("d20", 6, true), die("d6", 4)] }

describe("DiceTray3D without WebGL", () => {
  it("shows the values in plain, the discarded one struck", () => {
    render(<DiceTray3D roll={roll} labels={labels} />)
    expect(screen.getByText("Affichage sans animation 3D.")).toBeTruthy()
    const group = screen.getByRole("group", { name: "Dés lancés : d20 : 17, d20 : 6, d6 : 4" })
    expect(group.querySelectorAll("li")).toHaveLength(3)
    expect(group.querySelector("s").textContent).toContain("d20 : 6")
    expect(document.querySelector("[data-phase='plain']")).not.toBeNull()
  })

  it("tells the caller the roll is settled at once", () => {
    const onSettled = vi.fn()
    render(<DiceTray3D roll={roll} labels={labels} onSettled={onSettled} />)
    expect(onSettled).toHaveBeenCalledWith(roll)
  })

  it("loads three.js and the physics only on demand, never at import", () => {
    const engine = readFileSync(join(process.cwd(), "app/frontend/components/dice/diceTrayEngine.js"), "utf8")
    const popup = readFileSync(join(process.cwd(), "app/frontend/components/dice/DicePopup.jsx"), "utf8")
    expect(engine).not.toMatch(/^import .* from "(three|cannon-es)"/m)
    expect(engine).toMatch(/import\("three"\)/)
    expect(`${engine}${popup}`).not.toMatch(/from "cannon-es"/)
  })
})

describe("simulateInWorker without Worker", () => {
  it("runs the same simulation on the calling thread", async () => {
    const record = await simulateInWorker(["d20", "d6"], 99)
    expect(record.finals).toHaveLength(2)
    expect(record.steps).toBeGreaterThan(60)
  })
})

describe("SoundToggle", () => {
  beforeEach(() => window.localStorage.clear())

  it("is off by default and stays in this browser", () => {
    const onChange = vi.fn()
    render(<SoundToggle labels={labels} onChange={onChange} />)
    const toggle = screen.getByRole("checkbox", { name: "Son des dés" })
    expect(toggle.checked).toBe(false)
    expect(window.localStorage.getItem("wm84.dice.sound")).toBeNull()
  })

  it("remembers its state locally once turned on", () => {
    window.AudioContext = class { constructor() { this.sampleRate = 8000 } createBuffer(c, n) { return { getChannelData: () => new Float32Array(n) } } resume() {} }
    render(<SoundToggle labels={labels} />)
    fireEvent.click(screen.getByRole("checkbox", { name: "Son des dés" }))
    expect(window.localStorage.getItem("wm84.dice.sound")).toBe("on")
    expect(screen.getByRole("checkbox", { name: "Son des dés" }).checked).toBe(true)
    delete window.AudioContext
  })
})

describe("DiceStyleEditor", () => {
  it("offers 8 colours and 4 finishes, accent and mat by default", () => {
    const onChange = vi.fn()
    render(<DiceStyleEditor labels={labels} onChange={onChange} />)
    expect(screen.getAllByRole("radio")).toHaveLength(8)
    expect(screen.getByRole("radio", { name: "Magenta" }).checked).toBe(true)
    const finishes = screen.getByRole("group", { name: "Finition" })
    expect(finishes.querySelectorAll("button")).toHaveLength(4)
    expect(screen.getByRole("button", { name: "Mat" }).getAttribute("aria-pressed")).toBe("true")
    fireEvent.click(screen.getByRole("radio", { name: "Vert forêt" }))
    expect(onChange).toHaveBeenLastCalledWith({ color: "forest", finish: "mat" })
    fireEvent.click(screen.getByRole("button", { name: "Nacré" }))
    expect(onChange).toHaveBeenLastCalledWith({ color: "forest", finish: "nacre" })
    expect(screen.getByRole("img").getAttribute("aria-label")).toBe("Dé à vingt faces, Vert forêt, finition nacré")
  })
})

describe("DicePopup", () => {
  beforeEach(() => {
    window.localStorage.clear()
    HTMLDialogElement.prototype.showModal = function showModal() { this.setAttribute("open", "") }
    HTMLDialogElement.prototype.close = function close() { this.removeAttribute("open"); this.dispatchEvent(new Event("close")) }
  })
  afterEach(() => vi.restoreAllMocks())

  it("stays closed until opened, then asks the server for a roll and reads the result", async () => {
    const onRoll = vi.fn().mockResolvedValue({ ...roll, who: "Maëlle", modifier: 2, total: 23, critical: null, mode: "advantage", advType: "d20" })
    render(<DicePopup labels={labels} onRoll={onRoll} />)
    expect(document.querySelector("dialog").open).toBe(false)
    expect(document.querySelector(".dice-popup__body")).toBeNull()
    fireEvent.click(screen.getByRole("button", { name: "Lancer les dés" }))
    expect(document.querySelector("dialog").open).toBe(true)
    await act(async () => { fireEvent.click(screen.getByRole("button", { name: "Lancer" })) })
    expect(onRoll).toHaveBeenCalledWith({ kind: "virtual", counts: { d20: 1 }, mode: "normal", advType: "d20", modifier: 0 })
    expect(document.querySelector(".dice-readout__figure").textContent).toBe("23")
    expect(screen.getAllByRole("listitem").some((li) => li.textContent.includes("Lancer virtuel"))).toBe(true)
  })

  it("sends the values of a physical roll", async () => {
    const onRoll = vi.fn().mockResolvedValue(result([die("d20", 15)], { total: 15 }))
    render(<DicePopup labels={labels} onRoll={onRoll} startOpen />)
    fireEvent.click(screen.getByRole("button", { name: "Lancer physique" }))
    fireEvent.change(screen.getByLabelText("Résultats de vos dés"), { target: { value: "15" } })
    await act(async () => { fireEvent.click(screen.getByRole("button", { name: "Enregistrer le lancer" })) })
    expect(onRoll).toHaveBeenCalledWith(expect.objectContaining({ kind: "physical", values: [15], mode: "normal" }))
  })

  it("shows a retry when the server refuses", async () => {
    const onRoll = vi.fn().mockRejectedValueOnce(new Error("no")).mockResolvedValue(result([die("d20", 3)], { total: 3 }))
    render(<DicePopup labels={labels} onRoll={onRoll} startOpen />)
    await act(async () => { fireEvent.click(screen.getByRole("button", { name: "Lancer" })) })
    expect(screen.getByRole("alert").textContent).toContain("n'a pas pu être enregistré")
    await act(async () => { fireEvent.click(screen.getByRole("button", { name: "Réessayer" })) })
    expect(onRoll).toHaveBeenCalledTimes(2)
  })
})

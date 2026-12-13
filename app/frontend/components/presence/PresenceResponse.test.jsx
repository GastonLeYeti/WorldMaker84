import { fireEvent, render, screen } from "@testing-library/react"
import { describe, expect, it, vi } from "vitest"
import PresenceResponse from "./PresenceResponse"

const labels = {
  group: "Votre réponse", answer_yes: "Oui", answer_no: "Non", answer_maybe: "Peut-être", counts: "Réponses de la table",
  count_yes: "Oui : %{count}", count_no: "Non : %{count}", count_maybe: "Peut-être : %{count}", count_none: "Sans réponse : %{count}",
}
const counts = { present: 3, absent: 1, maybe: 2, no_response: 1 }

describe("PresenceResponse", () => {
  it("offers Yes, No and Maybe as buttons in a named group, none pressed without an answer", () => {
    render(<PresenceResponse counts={counts} labels={labels} onAnswer={() => {}} />)
    const group = screen.getByRole("group", { name: "Votre réponse" })
    const buttons = group.querySelectorAll("button")
    expect([...buttons].map((button) => button.textContent)).toEqual(["Oui", "Non", "Peut-être"])
    expect([...buttons].map((button) => button.getAttribute("aria-pressed"))).toEqual(["false", "false", "false"])
  })

  it("announces the current answer with aria-pressed", () => {
    render(<PresenceResponse current="maybe" counts={counts} labels={labels} onAnswer={() => {}} />)
    expect(screen.getByRole("button", { name: "Peut-être" }).getAttribute("aria-pressed")).toBe("true")
    expect(screen.getByRole("button", { name: "Oui" }).getAttribute("aria-pressed")).toBe("false")
  })

  it("reports the answer chosen, as the status the server records", () => {
    const onAnswer = vi.fn()
    render(<PresenceResponse counts={counts} labels={labels} onAnswer={onAnswer} />)
    fireEvent.click(screen.getByRole("button", { name: "Non" }))
    expect(onAnswer).toHaveBeenCalledWith("absent")
  })

  it("writes the count of the table and offers no reminder", () => {
    render(<PresenceResponse counts={counts} labels={labels} onAnswer={() => {}} />)
    const list = screen.getByRole("list", { name: "Réponses de la table" })
    expect([...list.querySelectorAll("li")].map((item) => item.textContent)).toEqual(["Oui : 3", "Non : 1", "Peut-être : 2", "Sans réponse : 1"])
    expect(screen.queryByRole("button", { name: /relanc/i })).toBeNull()
    expect(screen.getAllByRole("button")).toHaveLength(3)
  })

  it("disables the three answers while one is being saved", () => {
    render(<PresenceResponse counts={counts} labels={labels} onAnswer={() => {}} disabled />)
    screen.getAllByRole("button").forEach((button) => expect(button.disabled).toBe(true))
  })
})

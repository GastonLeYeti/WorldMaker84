import { render, screen } from "@testing-library/react"
import { describe, expect, it } from "vitest"
import { labels as combatLabels } from "../combat/labels.fixture"
import { die, labels as diceLabels, result } from "../dice/diceTestKit"
import TvExpiryBanner from "./TvExpiryBanner"
import TvHeader from "./TvHeader"
import TvInitiativeBand from "./TvInitiativeBand"
import TvRollBand from "./TvRollBand"

const INTERACTIVE = "button, a[href], input, select, textarea, [tabindex]"

describe("TvHeader", () => {
  const labels = { mode: "Mode de jeu", combat: "Combat", exploration: "Exploration" }

  it("shows the name of the party as the page heading and the mode in words", () => {
    render(<TvHeader partyName="Les Cendres de Valmorne" mode="combat" labels={labels} />)
    expect(screen.getByRole("heading", { level: 1 }).textContent).toBe("Les Cendres de Valmorne")
    expect(screen.getByText("Combat")).toBeTruthy()
    expect(screen.getByText(/Mode de jeu/)).toBeTruthy()
  })

  it("names the exploration mode and carries no control", () => {
    const { container } = render(<TvHeader partyName="Valmorne" mode="exploration" labels={labels} />)
    expect(screen.getByText("Exploration")).toBeTruthy()
    expect(screen.queryByText("Combat")).toBeNull()
    expect(container.querySelector(INTERACTIVE)).toBeNull()
  })
})

describe("TvInitiativeBand", () => {
  const participants = [
    { id: 1, name: "Nessa", kind: "player", initiative: 19, current: true, hp: { current: 16, max: 20, state: "wounded" } },
    { id: 2, name: "Goule", kind: "hostile", initiative: 15, tie: "t", hp: { current: 0, max: 18, state: "down" } },
  ]

  it("lists the names and the order in large print, never a hit point nor a state", () => {
    const { container } = render(<TvInitiativeBand round={2} participants={participants} labels={combatLabels.initiative_order} />)
    expect(container.querySelector(".initiative-order--tv")).not.toBeNull()
    expect(screen.getByText("Nessa")).toBeTruthy()
    expect(screen.getByText("Goule")).toBeTruthy()
    expect(screen.queryByRole("meter")).toBeNull()
    expect(container.textContent).not.toMatch(/Blessé|Critique|À terre|PV|Égalité/)
    expect(screen.getAllByRole("listitem")[0].getAttribute("aria-current")).toBe("step")
  })

  it("carries no control and says so when nobody fights yet", () => {
    const { container } = render(<TvInitiativeBand round={1} participants={[]} labels={combatLabels.initiative_order} />)
    expect(screen.getByText("Aucun participant.")).toBeTruthy()
    expect(container.querySelector(INTERACTIVE)).toBeNull()
  })
})

describe("TvRollBand", () => {
  const entries = [
    { id: "a", who: "Maëlle", kind: "virtual", result: { ...result([die("d20", 14)], { modifier: 2, total: 16 }), defense: 15, verdict: "hit" } },
  ]

  it("shows who rolled, the dice and the total in large print", () => {
    const { container } = render(<TvRollBand entries={entries} labels={diceLabels} />)
    expect(container.querySelector(".dice-history--tv")).not.toBeNull()
    expect(screen.getByText("Maëlle")).toBeTruthy()
    expect(container.querySelector(".dice-history__total").textContent).toBe("16")
  })

  it("never shows the Defense of a target nor the verdict of an attack", () => {
    const { container } = render(<TvRollBand entries={entries} labels={diceLabels} />)
    expect(container.textContent).not.toMatch(/Défense|Touché|Raté|15/)
  })

  it("says so when nobody rolled and carries no control", () => {
    const { container } = render(<TvRollBand entries={[]} labels={diceLabels} />)
    expect(container.querySelector(".dice-history__empty")).not.toBeNull()
    expect(container.querySelector(INTERACTIVE)).toBeNull()
  })
})

describe("TvExpiryBanner", () => {
  const labels = { ending_soon: "Fin du mode TV dans 1 h", not_found_title: "Lien introuvable", not_found_hint: "Demandez-en un nouveau au MJ." }

  it("announces the end of the mode in a status region, text only", () => {
    const { container } = render(<TvExpiryBanner kind="ending_soon" labels={labels} />)
    expect(screen.getByRole("status").textContent).toBe("Fin du mode TV dans 1 h")
    expect(container.querySelector(INTERACTIVE)).toBeNull()
  })

  it("keeps the status region when the banner is hidden", () => {
    render(<TvExpiryBanner kind="ending_soon" visible={false} labels={labels} />)
    expect(screen.getByRole("status").textContent).toBe("")
  })

  it("says the link is unknown or expired, with no control and no trace of a party", () => {
    const { container } = render(<TvExpiryBanner kind="not_found" labels={labels} />)
    expect(screen.getByText("Lien introuvable")).toBeTruthy()
    expect(screen.getByText("Demandez-en un nouveau au MJ.")).toBeTruthy()
    expect(container.querySelector(INTERACTIVE)).toBeNull()
  })
})

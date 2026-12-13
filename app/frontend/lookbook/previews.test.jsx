import { act } from "react"
import { afterEach, beforeEach, describe, expect, it } from "vitest"
import { mountPreviews, PREVIEWS } from "./previews"

globalThis.IS_REACT_ACT_ENVIRONMENT = true

beforeEach(() => {
  document.body.innerHTML = ""
})

afterEach(() => {
  document.body.innerHTML = ""
})

describe("mountPreviews", () => {
  it("mounts the component named by data-react-preview with the JSON props", async () => {
    const element = document.createElement("div")
    element.dataset.reactPreview = "tv-screen"
    element.dataset.previewProps = JSON.stringify({ partyId: 1, labels: { ending_soon: "Fin proche" } })
    element.dataset.previewStub = JSON.stringify({ cable: [{ event: "tv_ending_soon" }] })
    document.body.append(element)

    await act(async () => mountPreviews())
    await act(async () => new Promise((resolve) => setTimeout(resolve, 10)))

    expect(element.textContent).toContain("Fin proche")
  })

  it("gives a component that subscribes a silent cable when the preview scripts none", async () => {
    const element = document.createElement("div")
    element.dataset.reactPreview = "tv-screen"
    element.dataset.previewProps = JSON.stringify({ partyId: 1, labels: { ending_soon: "Fin proche" } })
    document.body.append(element)

    await act(async () => mountPreviews())
    await act(async () => new Promise((resolve) => setTimeout(resolve, 10)))

    expect(element.querySelector(".tv-screen")).not.toBeNull()
    expect(element.textContent).not.toContain("Fin proche")
  })

  it("drives the real link panel to the state a preview names (opened, then copied)", async () => {
    const labels = { title: "Mode TV", open: "Ouvrir le mode TV", copy: "Copier le lien", copied: "Lien copié.", open_screen: "Ouvrir l'écran", cut: "Couper", regenerate: "Régénérer", active: "Actif", expires: "Fin :", error: "Erreur" }
    const element = document.createElement("div")
    element.dataset.reactPreview = "tv-link-panel"
    element.dataset.previewProps = JSON.stringify({ partyId: 1, labels, steps: ["open", "copy"] })
    element.dataset.previewStub = JSON.stringify({
      routes: [
        { path: "/parties/1/tv_link", status: 200, body: { active: false } },
        { path: "/parties/1/tv_link", method: "POST", status: 200, body: { url: "https://tv.test/x-abc", expires_at: "2026-12-14T10:00:00Z" } },
      ],
    })
    document.body.append(element)

    await act(async () => mountPreviews())
    await act(async () => new Promise((resolve) => setTimeout(resolve, 300)))

    expect(element.textContent).toContain("https://tv.test/x-abc")
    expect(element.textContent).toContain("Lien copié.")
  })

  it("keeps the answer chosen in the presence response preview", async () => {
    const labels = { group: "Votre réponse", answer_yes: "Oui", answer_no: "Non", answer_maybe: "Peut-être", counts: "Réponses", count_yes: "Oui : %{count}", count_no: "Non : %{count}", count_maybe: "Peut-être : %{count}", count_none: "Sans réponse : %{count}" }
    const element = document.createElement("div")
    element.dataset.reactPreview = "presence-response"
    element.dataset.previewProps = JSON.stringify({ initial: null, counts: { present: 1 }, labels })
    document.body.append(element)

    await act(async () => mountPreviews())
    await act(async () => element.querySelector("button:nth-of-type(2)").click())

    expect(element.querySelector("[aria-pressed=true]").textContent).toBe("Non")
  })

  it("leaves a mount point with an unknown name alone", () => {
    const element = document.createElement("div")
    element.dataset.reactPreview = "unknown"
    document.body.append(element)

    mountPreviews()

    expect(element.innerHTML).toBe("")
  })

  it("registers a component or a wrapper under every name", () => {
    Object.values(PREVIEWS).forEach((component) => expect(typeof component).toBe("function"))
  })
})

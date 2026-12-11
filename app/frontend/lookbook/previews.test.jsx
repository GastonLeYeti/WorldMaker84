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

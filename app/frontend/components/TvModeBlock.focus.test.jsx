import { act, fireEvent, render, screen, waitFor } from "@testing-library/react"
import { afterEach, describe, expect, it, vi } from "vitest"
import TvModeBlock from "./TvModeBlock"

const labels = {
  title: "Mode TV", open: "Ouvrir le mode TV", copy: "Copier le lien", copied: "Copié", open_screen: "Ouvrir l'écran TV",
  cut: "Couper le mode TV", regenerate: "Régénérer le lien", active: "Actif", expires: "Fin prévue :",
  confirm_cut: "Couper ?", confirm_regenerate: "Régénérer ?", confirm: "Confirmer", cancel: "Annuler",
  error: "Erreur", ending_soon: "Bientôt", extend_yes: "Oui", extend_no: "Non",
}
const cable = { subscriptions: { create: () => ({ unsubscribe() {} }) }, disconnect() {} }

function answer(body, status = 200) {
  return { ok: status < 400, status, json: async () => body, text: async () => JSON.stringify(body) }
}

afterEach(() => vi.unstubAllGlobals())

describe("focus after a confirmed action", () => {
  it("goes back to the block heading once the confirmation has disappeared", async () => {
    vi.stubGlobal("fetch", vi.fn(async () => answer({ active: true, expires_at: "2026-12-04T05:37:00Z" })))
    render(<TvModeBlock partyId={1} labels={labels} createCable={() => cable} />)
    const heading = screen.getByRole("heading", { name: labels.title })

    for (const action of [labels.regenerate, labels.cut]) {
      fireEvent.click(await screen.findByRole("button", { name: action }))
      await act(async () => fireEvent.click(screen.getByRole("button", { name: labels.confirm })))
      await waitFor(() => expect(document.activeElement).toBe(heading))
      if (action === labels.regenerate) heading.blur()
    }
  })
})

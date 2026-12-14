// Acceptance (presence feeds the dice key): DiceIsland gives DicePopup the
// `players` read from the presence of the table.
//
// Contract fixed for the developer: the members of `initial_state.presence`
// and of each `presence_changed` received on the PartyChannel subscription
// that DiceIsland already holds become the `players` prop of DicePopup, one
// entry `{ id, name, color, finish, online }` per member of role "player"
// (name = pseudo, color and finish = dice_style, id any stable unique value).
// The popup then shows the section "Dés des joueurs" with each pseudo, and
// the key follows later presence_changed events (online or offline written).
import { act, fireEvent, render, screen } from "@testing-library/react"
import { beforeEach, describe, expect, it, vi } from "vitest"
import DiceIsland from "./DiceIsland"
import { labels } from "./dice/diceTestKit"

vi.mock("./dice/DiceTray3D", () => ({ default: () => <div data-testid="tray" /> }))

let handlers

function cable() {
  const consumer = {
    subscriptions: { create: vi.fn((_identifier, h) => { handlers = h; return { unsubscribe() {}, perform: vi.fn(), send: vi.fn() } }) },
    disconnect() {},
  }
  return () => consumer
}

const member = (pseudo, online, color = "accent", finish = "mat", role = "player") => ({ pseudo, role, online, dice_style: { color, finish } })

async function mount() {
  vi.stubGlobal("fetch", vi.fn(() => Promise.resolve({ ok: true, status: 200, json: () => Promise.resolve([]) })))
  render(<DiceIsland partyId={42} labels={labels} createCable={cable()} />)
  await act(async () => {})
}

const send = (data) => act(() => { handlers.received(data) })
const openPopup = () => fireEvent.click(screen.getByRole("button", { name: "Lancer les dés" }))

describe("DiceIsland with the presence of the table", () => {
  beforeEach(() => {
    HTMLDialogElement.prototype.showModal = function showModal() { this.setAttribute("open", "") }
    HTMLDialogElement.prototype.close = function close() { this.removeAttribute("open") }
    window.matchMedia = vi.fn(() => ({ matches: false, addEventListener() {}, removeEventListener() {}, addListener() {}, removeListener() {} }))
  })

  it("shows no section before any presence is known", async () => {
    await mount()
    openPopup()

    expect(screen.queryByText("Dés des joueurs")).toBeNull()
  })

  it("shows the section with the pseudo and the dice style of the players of the initial state", async () => {
    await mount()
    send({ event: "initial_state", map: null, presence: { members: [member("MJ", true, "graphite", "mat", "gm"), member("Maëlle", true, "violet", "nacre")] } })
    openPopup()

    expect(screen.getByText("Dés des joueurs")).toBeTruthy()
    expect(screen.getByText(/Maëlle/)).toBeTruthy()
    expect(screen.getByText(new RegExp(labels.colors.violet, "i"))).toBeTruthy()
  })

  it("follows presence_changed: a new style and the offline state are written", async () => {
    await mount()
    send({ event: "presence_changed", members: [member("Maëlle", true, "violet", "nacre")] })
    send({ event: "presence_changed", members: [member("Maëlle", false, "forest", "verre")] })
    openPopup()

    expect(screen.getByText(new RegExp(`Maëlle.*${labels.key.offline}`))).toBeTruthy()
    expect(screen.getByText(new RegExp(labels.colors.forest, "i"))).toBeTruthy()
    expect(screen.queryByText(new RegExp(labels.colors.violet, "i"))).toBeNull()
  })
})

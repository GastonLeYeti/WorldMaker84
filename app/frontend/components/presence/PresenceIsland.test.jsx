// Acceptance (presence in the party bar): the pile of the players' pawns.
//
// Contract fixed for the developer:
// - default export of app/frontend/components/presence/PresenceIsland.jsx,
//   registered as `presence` in the REGISTRY of app/frontend/islands.jsx.
//   Props: `partyId`, `role` ("gm" | "player"), `labels` (the
//   `library_tv.presence_stack` texts of fr.yml: title, online, offline,
//   tv_connected; %{name} filled) and an optional `createCable` (consumer
//   factory, as MapIsland);
// - it subscribes to `{ channel: "PartyChannel", party_id: partyId }`, receive
//   only (it never calls perform or send), and draws the list `members` of
//   `initial_state.presence` then of each `presence_changed` (same shape:
//   `{ members: [{ pseudo, role, online, dice_style }], tv_connected? }`);
// - markup as the server-rendered PresenceStackComponent: a list labelled with
//   `labels.title`, one <li class="ds-presence__item ds-presence__item--online"
//   | "--offline"> per member holding a visually hidden text `labels.online` /
//   `labels.offline` (the state is written, never the colour or the dash alone);
// - the "TV connectée" chip (`labels.tv_connected`) shows for role "gm" when
//   `tv_connected` is true, never for a player, even if the message carries it.
import { act, render, screen, within } from "@testing-library/react"
import { readFileSync } from "node:fs"
import { join } from "node:path"
import process from "node:process"
import yaml from "js-yaml"
import { describe, expect, it, vi } from "vitest"
import PresenceIsland from "./PresenceIsland"

const labels = yaml.load(readFileSync(join(process.cwd(), "config/locales/fr.yml"), "utf8")).fr.library_tv.presence_stack

const member = (pseudo, online, role = "player") => ({ pseudo, role, online, dice_style: { color: "accent", finish: "mat" } })

function fakeCable() {
  const handlers = {}
  const subscription = { perform: vi.fn(), send: vi.fn(), unsubscribe: vi.fn() }
  const consumer = {
    subscriptions: { create: vi.fn((_identifier, callbacks) => { Object.assign(handlers, callbacks); return subscription }) },
    send: vi.fn(),
    disconnect: vi.fn(),
  }
  return { consumer, handlers, subscription, createCable: () => consumer }
}

function mount(role = "player") {
  const cable = fakeCable()
  render(<PresenceIsland partyId={42} role={role} labels={labels} createCable={cable.createCable} />)
  return cable
}

const send = (cable, data) => act(() => { cable.handlers.received(data) })

describe("PresenceIsland", () => {
  it("subscribes to the party channel, receive only", () => {
    const cable = mount()

    expect(cable.consumer.subscriptions.create).toHaveBeenCalledWith({ channel: "PartyChannel", party_id: 42 }, expect.any(Object))
    expect(cable.subscription.perform).not.toHaveBeenCalled()
    expect(cable.subscription.send).not.toHaveBeenCalled()
  })

  it("draws the members of the initial state, the state written for assistive technology", () => {
    const cable = mount()
    send(cable, { event: "initial_state", map: null, presence: { members: [member("MJ", true, "gm"), member("Maëlle", true), member("Brune", false)] } })

    const list = screen.getByRole("list", { name: labels.title })
    const items = within(list).getAllByRole("listitem")
    expect(items).toHaveLength(3)
    expect(items[1].textContent).toContain("Maëlle, connecté")
    expect(items[1].className).toContain("ds-presence__item--online")
    expect(items[2].textContent).toContain("Brune, hors ligne")
    expect(items[2].className).toContain("ds-presence__item--offline")
  })

  it("updates the pile on presence_changed: a pawn goes from full to dashed and back", () => {
    const cable = mount()
    send(cable, { event: "presence_changed", members: [member("Maëlle", true)] })
    expect(screen.getByText("Maëlle, connecté").closest("li").className).toContain("--online")

    send(cable, { event: "presence_changed", members: [member("Maëlle", false)] })
    expect(screen.queryByText("Maëlle, connecté")).toBeNull()
    expect(screen.getByText("Maëlle, hors ligne").closest("li").className).toContain("--offline")

    send(cable, { event: "presence_changed", members: [member("Maëlle", true), member("Brune", true)] })
    expect(screen.getAllByRole("listitem")).toHaveLength(2)
  })

  it("shows TV connectée to the game master only, and follows its changes", () => {
    const gm = mount("gm")
    send(gm, { event: "presence_changed", members: [member("MJ", true, "gm")], tv_connected: true })
    expect(screen.getByText(labels.tv_connected)).toBeTruthy()

    send(gm, { event: "presence_changed", members: [member("MJ", true, "gm")], tv_connected: false })
    expect(screen.queryByText(labels.tv_connected)).toBeNull()
  })

  it("never shows TV connectée to a player, even if a message carried tv_connected", () => {
    const cable = mount("player")
    send(cable, { event: "presence_changed", members: [member("Maëlle", true)], tv_connected: true })

    expect(screen.queryByText(labels.tv_connected)).toBeNull()
  })

  it("ignores the other events of the channel", () => {
    const cable = mount()
    send(cable, { event: "presence_changed", members: [member("Maëlle", true)] })
    send(cable, { event: "token_moved", token_id: 1, x: 2, y: 3 })

    expect(screen.getAllByRole("listitem")).toHaveLength(1)
  })
})

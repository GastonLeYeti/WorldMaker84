// Acceptance (ticket "Écran : page publique du mode TV (bandeau « fin du mode
// TV dans 1 h » et page « introuvable »)"), browser side.
//
// Contract asked of the developer (the ticket leaves the names free, the tests
// need fixed ones):
// - default export of app/frontend/components/TvScreen.jsx, registered as
//   `tv_screen` in the REGISTRY of app/frontend/islands.jsx. Props: `partyId`,
//   `labels` (texts of config/locales/fr.yml, key used here: ending_soon) and
//   an optional `createCable` (consumer factory, as MapIsland). By default the
//   consumer is `createConsumer(url)` of @rails/actioncable, where `url`
//   carries the query parameter `tv_secret` = the secret of the page address,
//   i.e. what follows the last "-" of `window.location.pathname`
//   (docs/flux-temps-reel.md, flow 7);
// - it subscribes to `{ channel: "TvChannel", party_id: partyId }` and never
//   sends anything on the WebSocket (no perform / send);
// - `{ event: "tv_ending_soon" }` shows the banner: an element of class
//   `tv-screen__ending-soon` whose text is `labels.ending_soon`, inside a
//   region announced to assistive technologies (`role="status"` or
//   `aria-live`); `{ event: "tv_extended" }` removes it. Never a button, link
//   or field, even when a message carries `extendable: true`;
// - when the server closes the subscription (the `disconnected` or
//   `rejected` callback of the subscription), the page reloads its own address
//   with `window.location.reload()`, so that the server answers the common
//   not-found page; the island then shows nothing of the party.
import { act, render, screen } from "@testing-library/react"
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest"
import { createConsumer } from "@rails/actioncable"
import TvScreen from "./TvScreen"
import { mountIslands, unmountIslands } from "../islands"

vi.mock("@rails/actioncable", () => ({
  createConsumer: vi.fn(() => ({
    subscriptions: { create: () => ({ perform() {}, send() {}, unsubscribe() {} }) },
    send() {},
    disconnect() {},
  })),
}))

const PARTY_ID = 42
const SECRET = "Ab3dEf6hIj9kLm2nOp5qRs8tUv1wXy4zAb7cDe0f"
const PAGE_PATH = `/tv/2026-12-03-les-brumes-dys-${SECRET}`
const labels = { ending_soon: "Fin du mode TV dans 1 h" }
const INTERACTIVE = "button, a[href], input, select, textarea"

// A cable consumer double that records the subscription and what is sent.
function fakeCable() {
  const handlers = {}
  const subscription = { perform: vi.fn(), send: vi.fn(), unsubscribe: vi.fn() }
  const consumer = {
    subscriptions: {
      create: vi.fn((_identifier, callbacks) => {
        Object.assign(handlers, callbacks)
        return subscription
      }),
    },
    send: vi.fn(),
    disconnect: vi.fn(),
  }
  return { consumer, handlers, subscription, createCable: () => consumer }
}

function renderScreen(cable, props = {}) {
  return render(<TvScreen partyId={PARTY_ID} labels={labels} createCable={cable.createCable} {...props} />)
}

function banner() {
  return screen.queryByText(labels.ending_soon)
}

const originalLocation = window.location
let reload

beforeEach(() => {
  reload = vi.fn()
  Object.defineProperty(window, "location", {
    configurable: true,
    value: { ...originalLocation, pathname: PAGE_PATH, href: `http://localhost${PAGE_PATH}`, reload },
  })
})

afterEach(() => {
  Object.defineProperty(window, "location", { configurable: true, value: originalLocation })
  act(() => unmountIslands())
  document.body.innerHTML = ""
  vi.clearAllMocks()
})

describe("TV screen: subscription to the screen stream", () => {
  it("subscribes to the TvChannel of the party, receive only", () => {
    const cable = fakeCable()
    renderScreen(cable)

    act(() => cable.handlers.received({ event: "tv_ending_soon" }))
    act(() => cable.handlers.received({ event: "tv_extended" }))

    expect(cable.consumer.subscriptions.create).toHaveBeenCalledTimes(1)
    expect(cable.consumer.subscriptions.create.mock.calls[0][0]).toEqual({ channel: "TvChannel", party_id: PARTY_ID })
    expect(cable.subscription.perform).not.toHaveBeenCalled()
    expect(cable.subscription.send).not.toHaveBeenCalled()
    expect(cable.consumer.send).not.toHaveBeenCalled()
  })

  it("connects by default with the secret of its own address in the tv_secret parameter", () => {
    render(<TvScreen partyId={PARTY_ID} labels={labels} />)

    expect(createConsumer).toHaveBeenCalled()
    const url = String(createConsumer.mock.calls[0][0] ?? "")
    expect(url).toMatch(new RegExp(`[?&]tv_secret=${SECRET}(&|$)`))
  })

  it("is mounted from the page by its data-island container", () => {
    document.body.innerHTML = `<div data-island="tv_screen" data-island-props='${JSON.stringify({ partyId: PARTY_ID, labels })}'></div>`

    act(() => mountIslands())

    expect(createConsumer).toHaveBeenCalled()
  })
})

describe("TV screen: banner « Fin du mode TV dans 1 h » on tv_ending_soon, removed on tv_extended", () => {
  it("shows no banner before the signal", () => {
    const cable = fakeCable()
    renderScreen(cable)

    expect(banner()).toBeNull()
  })

  it("shows the banner text of config/locales/fr.yml when the server broadcasts tv_ending_soon", () => {
    const cable = fakeCable()
    renderScreen(cable)

    act(() => cable.handlers.received({ event: "tv_ending_soon" }))

    expect(banner()).not.toBeNull()
  })

  it("takes the banner text from the labels, never a text written in the component", () => {
    const cable = fakeCable()
    renderScreen(cable, { labels: { ending_soon: "Libellé venu des locales" } })

    act(() => cable.handlers.received({ event: "tv_ending_soon" }))

    expect(screen.queryByText("Libellé venu des locales")).not.toBeNull()
  })

  it("announces the banner to assistive technologies (role=status or aria-live)", () => {
    const cable = fakeCable()
    renderScreen(cable)

    act(() => cable.handlers.received({ event: "tv_ending_soon" }))

    expect(banner()?.closest('[role="status"], [aria-live]')).not.toBeNull()
  })

  it("holds no button, link nor field, even when a message carries extendable: true", () => {
    const cable = fakeCable()
    const { container } = renderScreen(cable)

    act(() => cable.handlers.received({ event: "tv_ending_soon", extendable: true }))

    expect(banner()).not.toBeNull()
    expect(container.querySelectorAll(INTERACTIVE)).toHaveLength(0)
    expect(screen.queryAllByRole("button")).toHaveLength(0)
  })

  it("removes the banner when the server broadcasts tv_extended", () => {
    const cable = fakeCable()
    renderScreen(cable)
    act(() => cable.handlers.received({ event: "tv_ending_soon" }))
    expect(banner()).not.toBeNull()

    act(() => cable.handlers.received({ event: "tv_extended" }))

    expect(banner()).toBeNull()
  })

  it("ignores any other message", () => {
    const cable = fakeCable()
    renderScreen(cable)

    act(() => cable.handlers.received({ event: "tv_connected" }))

    expect(banner()).toBeNull()
  })
})

describe("TV screen: the server closes the subscription", () => {
  it("reloads its own address, without any action of the user, when the subscription is disconnected", () => {
    const cable = fakeCable()
    renderScreen(cable)
    act(() => cable.handlers.received({ event: "tv_ending_soon" }))

    act(() => cable.handlers.disconnected?.({ willAttemptReconnect: false }))

    expect(reload).toHaveBeenCalledTimes(1)
  })

  it("reloads its own address when the server told the client to reconnect (remote disconnect)", () => {
    const cable = fakeCable()
    renderScreen(cable)

    act(() => cable.handlers.disconnected?.({ willAttemptReconnect: true }))

    expect(reload).toHaveBeenCalled()
  })

  it("reloads its own address when the subscription is rejected", () => {
    const cable = fakeCable()
    renderScreen(cable)

    act(() => cable.handlers.rejected?.())

    expect(reload).toHaveBeenCalledTimes(1)
  })

  it("never reloads while the subscription stays open", () => {
    const cable = fakeCable()
    renderScreen(cable)

    act(() => cable.handlers.connected?.())
    act(() => cable.handlers.received({ event: "tv_ending_soon" }))
    act(() => cable.handlers.received({ event: "tv_extended" }))

    expect(cable.consumer.subscriptions.create).toHaveBeenCalledTimes(1)
    expect(reload).not.toHaveBeenCalled()
  })
})

describe("TV screen: design system only", () => {
  it("renders the banner text in an element of class tv-screen__ending-soon (sized by a typographic token)", () => {
    const cable = fakeCable()
    renderScreen(cable)

    act(() => cable.handlers.received({ event: "tv_ending_soon" }))

    expect(banner()?.closest(".tv-screen__ending-soon")).not.toBeNull()
  })

  it("writes no inline style, with or without the banner", () => {
    const cable = fakeCable()
    const { container } = renderScreen(cable)
    const withoutBanner = container.querySelectorAll("[style]").length

    act(() => cable.handlers.received({ event: "tv_ending_soon" }))

    expect(banner()).not.toBeNull()
    expect(withoutBanner).toBe(0)
    expect(container.querySelectorAll("[style]")).toHaveLength(0)
  })
})

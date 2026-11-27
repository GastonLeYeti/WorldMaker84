import { afterEach, describe, expect, it, vi } from "vitest"
import { act } from "@testing-library/react"

vi.mock("./components/DemoIsland", () => ({ default: () => <canvas data-testid="island" /> }))

import { mountIslands, unmountIslands } from "./islands"

const PAGE = '<div data-island="demo" data-island-props="{}"></div>'

describe("islands", () => {
  afterEach(() => {
    act(() => unmountIslands())
    document.body.innerHTML = ""
  })

  it("mounts an island only once however many times it is asked", () => {
    document.body.innerHTML = PAGE

    act(() => {
      mountIslands()
      mountIslands()
    })

    expect(document.querySelectorAll("canvas")).toHaveLength(1)
  })

  it("leaves the container empty after unmounting (clean Turbo snapshot)", () => {
    document.body.innerHTML = PAGE
    act(() => mountIslands())

    act(() => unmountIslands())

    expect(document.querySelectorAll("canvas")).toHaveLength(0)
  })

  it("ignores an unknown island", () => {
    document.body.innerHTML = '<div data-island="unknown"></div>'

    act(() => mountIslands())

    expect(document.querySelectorAll("canvas")).toHaveLength(0)
  })
})

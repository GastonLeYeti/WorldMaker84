import { describe, expect, it } from "vitest"

import { normalizeReadableId, pathWithGuests, refusalOf } from "./guestList"

describe("normalizeReadableId", () => {
  it("gives the stored form whatever was typed or pasted", () => {
    for (const typed of ["#ABC-1234", " abc-1234 ", "#abc‑1234", "# ABC - 1234"]) {
      expect(normalizeReadableId(typed)).toBe("#ABC-1234")
    }
    expect(normalizeReadableId("   ")).toBe("")
  })
})

describe("refusalOf", () => {
  const list = { listed: ["#ABC-1234"], own: "#GAN-0001", max: 10 }

  it("accepts a well-formed identifier that is not listed", () => {
    expect(refusalOf("#DEF-5678", list)).toBeNull()
  })

  it("names the reason of each refusal", () => {
    expect(refusalOf("", list)).toBe("blank")
    expect(refusalOf("#AB-12", list)).toBe("format")
    expect(refusalOf("#GAN-0001", list)).toBe("self")
    expect(refusalOf("#ABC-1234", list)).toBe("duplicate")
  })

  it("refuses everything once ten people are listed", () => {
    const listed = Array.from({ length: 10 }, (_, index) => `#AAA-000${index}`)
    expect(refusalOf("#DEF-5678", { ...list, listed })).toBe("full")
  })
})

describe("pathWithGuests", () => {
  it("replaces the guests of a path and keeps its other parameters", () => {
    const path = pathWithGuests("/parties/new?step=3&universe_id=4&invitee_ids%5B%5D=%23OLD-0000", ["#ABC-1234", "#DEF-5678"])
    const params = new URL(path, "http://localhost").searchParams

    expect(params.getAll("invitee_ids[]")).toEqual(["#ABC-1234", "#DEF-5678"])
    expect(params.get("step")).toBe("3")
    expect(params.get("universe_id")).toBe("4")
  })

  it("leaves no guest parameter for an empty list", () => {
    expect(pathWithGuests("/parties/new?universe_id=4&invitee_ids%5B%5D=%23OLD-0000", [])).toBe("/parties/new?universe_id=4")
  })
})

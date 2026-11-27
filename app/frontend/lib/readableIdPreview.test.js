import { readdirSync, readFileSync, statSync } from "node:fs"
import { join, dirname } from "node:path"
import { fileURLToPath } from "node:url"
import { describe, expect, it } from "vitest"

import { readableIdPreview } from "./readableIdPreview"

// Contract (ticket "Écran Inscription : onglet « Créer un compte »"): the
// readable identifier preview is a pure function of the pseudo, computed in the
// browser: `readableIdPreview(pseudo)` returns "#XYZ-????" (three capital
// letters, the four digits always masked). The server remains the reference
// for the letters actually attributed (parity is checked on the Rails side,
// spec/requests/signup_tab/readable_id_preview_parity_spec.rb).
const FRONTEND = join(dirname(fileURLToPath(import.meta.url)), "..")

function sourceFiles(directory) {
  return readdirSync(directory).flatMap((name) => {
    const path = join(directory, name)
    if (statSync(path).isDirectory()) return sourceFiles(path)
    return /\.(js|jsx)$/.test(name) && !/\.test\./.test(name) ? [path] : []
  })
}

describe("readableIdPreview", () => {
  it("gives #GAN-???? for « Gaston »: two first letters, last letter, digits masked", () => {
    expect(readableIdPreview("Gaston")).toBe("#GAN-????")
  })

  it("gives #MAY-???? for « Mallory » and #ZOO-???? for « Zorro »", () => {
    expect(readableIdPreview("Mallory")).toBe("#MAY-????")
    expect(readableIdPreview("Zorro")).toBe("#ZOO-????")
  })

  it("is case-insensitive on the pseudo and always capitalises the letters", () => {
    expect(readableIdPreview("gASTON")).toBe("#GAN-????")
  })

  it("never shows a digit of the identifier, whatever the pseudo", () => {
    for (const pseudo of ["Gaston", "A", "Al", "42", "Éloïse", "jean luc", "🐉🔥🐲", "", "   ", "a1b2c3"]) {
      expect(readableIdPreview(pseudo)).not.toMatch(/[0-9]{4}/)
    }
  })

  it("keeps the shape #XYZ-???? for the limit cases of the rule (short, digits, accents, spaces, emoji)", () => {
    for (const pseudo of ["A", "Al", "42", "Éloïse", "jean luc", "🐉🔥🐲"]) {
      expect(readableIdPreview(pseudo)).toMatch(/^#[A-Z]{3}-\?{4}$/)
    }
  })

  it("strips accents like the server: « Éloïse » starts with E and ends with E", () => {
    expect(readableIdPreview("Éloïse")).toBe("#ELE-????")
  })

  it("gives the same answer for the same pseudo (pure, no randomness)", () => {
    expect(readableIdPreview("Gaston")).toBe(readableIdPreview("Gaston"))
  })

  it("does not use the pseudo trailing spaces: « Gaston  » equals « Gaston »", () => {
    expect(readableIdPreview("Gaston  ")).toBe(readableIdPreview("Gaston"))
  })

  it("emits no request: nothing in the frontend that mentions the preview calls the network", () => {
    const files = sourceFiles(FRONTEND).filter((file) => /readableIdPreview|readable-id-preview/.test(readFileSync(file, "utf8")))

    expect(files.length).toBeGreaterThan(0)
    for (const file of files) {
      expect(readFileSync(file, "utf8")).not.toMatch(/\bfetch\s*\(|XMLHttpRequest|sendBeacon|axios|WebSocket|createConsumer/)
    }
  })
})

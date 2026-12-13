import { readFileSync } from "node:fs"
import { join } from "node:path"
import process from "node:process"
import yaml from "js-yaml"

// Test helper: the labels of the dice components, read from the locale file the
// pages read them from.
export const labels = yaml.load(readFileSync(join(process.cwd(), "config/locales/fr.yml"), "utf8")).fr.library_dice

// A die of a result.
export const die = (type, value, dropped = false) => ({ type, value, dropped, color: "accent", finish: "mat" })

// A result as the server sends it.
export const result = (dice, extra = {}) => ({ id: "r1", seed: 1, who: "Maëlle", dice, modifier: 0, critical: null, mode: "normal", advType: "d20", ...extra, total: extra.total ?? 0 })

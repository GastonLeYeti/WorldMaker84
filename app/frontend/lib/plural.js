// Picks the "one" or "other" text of a plural entry (the shape Rails i18n
// serialises) and fills its %{count}; a plain string is filled as it is.
import { fill } from "./fill"

export function plural(entry, count, values = {}) {
  const template = typeof entry === "string" ? entry : count === 1 ? entry.one : entry.other
  return fill(template, { count, ...values })
}

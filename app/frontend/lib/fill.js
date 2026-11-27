// Replaces each %{name} of +template+ by the matching value of +values+.
export function fill(template, values) {
  return String(template ?? "").replace(/%\{(\w+)\}/g, (_, name) => String(values[name] ?? ""))
}

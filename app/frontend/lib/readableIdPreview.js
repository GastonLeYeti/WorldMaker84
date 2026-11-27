// Preview of the readable account identifier, e.g. "Gaston" -> "#GAN-????".
//
// Display only: the server attributes the identifier at sign-up (ReadableId in
// app/domain/readable_id.rb) and stays the reference. This function mirrors its
// letter rule so that the three letters shown are the ones that will be
// attributed; the four digits are random and never shown. It makes no request.
// The module has no dependency so that the Stimulus controller (importmap) and
// the Vitest suite load the very same file.

const FILLER = "X"
const MASKED_DIGITS = "????"

// Only the A-Z letters of the pseudo, upper-cased, accents folded to their base
// letter. Digits, spaces, punctuation, emoji and other scripts are dropped.
function lettersOf(pseudo) {
  return String(pseudo ?? "").normalize("NFD").toUpperCase().replace(/[^A-Z]/g, "")
}

// First two letters + last letter, missing letters replaced by the filler.
function prefixOf(pseudo) {
  const letters = lettersOf(pseudo)
  const last = letters.length === 0 ? FILLER : letters[letters.length - 1]
  return letters.padEnd(2, FILLER).slice(0, 2) + last
}

export function readableIdPreview(pseudo) {
  return `#${prefixOf(pseudo)}-${MASKED_DIGITS}`
}

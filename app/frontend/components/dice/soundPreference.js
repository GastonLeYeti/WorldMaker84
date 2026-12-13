// The sound of the dice is a preference of this browser, never of the account.
// Off until the player turns it on.
const KEY = "wm84.dice.sound"

// True when the player turned the sound on in this browser.
export function readSoundPreference() {
  try {
    return window.localStorage.getItem(KEY) === "on"
  } catch {
    return false
  }
}

// Remembers the choice in this browser (silently ignored when storage is blocked).
export function writeSoundPreference(on) {
  try {
    window.localStorage.setItem(KEY, on ? "on" : "off")
  } catch {
    // Storage blocked: the choice only lasts for this page.
  }
}

// Contact sounds of the dice, synthesised with Web Audio (no audio file). Off by
// default; the preference lives in the browser (see soundPreference.js).
let context = null
let noise = null

// Creates the audio context (on a user gesture); false when unsupported.
export function enableSound() {
  if (!context) {
    const AudioContextClass = window.AudioContext || window.webkitAudioContext
    if (!AudioContextClass) return false
    context = new AudioContextClass()
    const n = Math.floor(context.sampleRate * 0.25)
    noise = context.createBuffer(1, n, context.sampleRate)
    const data = noise.getChannelData(0)
    for (let i = 0; i < n; i++) data[i] = (Math.random() * 2 - 1) * (1 - i / n) ** 6
  }
  context.resume()
  return true
}

// A short click: brighter against another die, duller on the table or a wall.
export function clack(velocity, kind) {
  if (!context) return
  const t = context.currentTime
  const source = context.createBufferSource()
  const filter = context.createBiquadFilter()
  const gain = context.createGain()
  source.buffer = noise
  filter.type = "bandpass"
  filter.frequency.value = kind === "die" ? 3200 + Math.random() * 900 : kind === "wall" ? 1500 : 1100 + Math.random() * 300
  filter.Q.value = kind === "die" ? 9 : 4
  gain.gain.setValueAtTime(Math.min(0.9, velocity / 14), t)
  gain.gain.exponentialRampToValueAtTime(0.0001, t + (kind === "die" ? 0.09 : 0.14))
  source.connect(filter).connect(gain).connect(context.destination)
  source.start(t)
  source.stop(t + 0.2)
}

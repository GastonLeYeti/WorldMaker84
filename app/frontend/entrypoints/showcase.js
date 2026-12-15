// Entry point of the home page: draws the final state of the connected table on the TV of the hero.
// The dice are never loaded here, their rest images stand on the table.
import { mountFog } from "../showcase/fogReveal"

const mountAll = () => document.querySelectorAll("canvas[data-fog]:not([data-mounted])").forEach((canvas) => {
  canvas.dataset.mounted = "true"
  mountFog(canvas)
})

mountAll()
document.addEventListener("turbo:load", mountAll)

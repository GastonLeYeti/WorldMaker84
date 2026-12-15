// Behaviour of the public showcase. The page reads fully without it.
// The scene of the hero TV is the one of the application home page (assets/fogReveal.js, copied by
// bin/site build); the 3D dice are the application's own and load only when the scene reaches the roll.
import { mountFog } from "./assets/fogReveal.js"

const loadDice = () => import("./dice/dice.js")
document.querySelectorAll("canvas[data-fog]").forEach((canvas) => mountFog(canvas, loadDice))

// MJ / player comparison: the range moves the split.
document.querySelectorAll(".v-compare").forEach((box) => {
  const range = box.querySelector("input")
  const update = () => box.style.setProperty("--split", `${range.value}%`)
  range.addEventListener("input", update)
  update()
});

// Feature tabs: the tab of the section in view is marked current;
// a sub-part (secrets, armes, brouillard) marks its parent tab.
(() => {
  const parent = { secrets: "partie", armes: "fiche", brouillard: "carte" }
  const links = new Map([...document.querySelectorAll(".v-tab")].map((a) => [a.hash.slice(1), a]))
  if (!links.size) return
  const observer = new IntersectionObserver((entries) => {
    entries.forEach((entry) => {
      if (!entry.isIntersecting) return
      const link = links.get(parent[entry.target.id] || entry.target.id)
      links.forEach((a) => a.removeAttribute("aria-current"))
      if (!link) return
      link.setAttribute("aria-current", "true")
      const bar = link.closest(".v-tabs")
      if (bar.scrollWidth > bar.clientWidth) bar.scrollTo({ left: link.offsetLeft - bar.clientWidth / 2 + link.clientWidth / 2 })
    })
  }, { rootMargin: "-45% 0px -50% 0px" })
  document.querySelectorAll(".v-feature, .v-hero").forEach((section) => observer.observe(section))
})()

// Entry point of the React island. Hotwire (Turbo and Stimulus) keeps being
// loaded by the importmap; this bundle only mounts the islands found in the
// page. Every page that needs an island includes this entry point.
import { mountIslands, unmountIslands } from "../islands"

mountIslands()
document.addEventListener("turbo:load", mountIslands)
// A tab opened from the rail only replaces the content frame: no turbo:load.
document.addEventListener("turbo:frame-load", mountIslands)
// Turbo snapshots the page before leaving it: unmount first so that a cached
// copy never holds a mounted canvas (it would be mounted twice on restore).
document.addEventListener("turbo:before-cache", unmountIslands)

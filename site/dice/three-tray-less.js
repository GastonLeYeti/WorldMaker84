// three.js as the dice scene of the application sees it on the showcase: the same library, except
// that the felt tray is invisible. The felt becomes a ShadowMaterial (it only keeps the shadows of the
// dice) and the rim has no geometry, so the dice lie directly on the table of the page.
// The application's own scene code is not modified.
import { BufferGeometry, Color, ShadowMaterial } from "three-original"

export * from "three-original"

// The felt: the scene sets its colour per theme, which a shadow catcher must ignore.
export class MeshStandardMaterial extends ShadowMaterial {
  constructor() {
    super({ opacity: 0.38 })
    const ignored = new Color(0x000000)
    ignored.set = () => ignored
    this.color = ignored
  }
}

// The rim of the tray: nothing to draw.
export class ExtrudeGeometry extends BufferGeometry {}

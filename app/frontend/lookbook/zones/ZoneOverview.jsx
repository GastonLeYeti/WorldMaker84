import { cellsInRange, resolveZone, SHAPES, toCell } from "../../lib/zoneShapes"
import { plural } from "../../lib/plural"
import ZoneBoard from "../../components/combat/zones/ZoneBoard"
import ZoneGlyph from "../../components/combat/zones/ZoneGlyph"

const CARD_CELL = 34
const NOTE_CELL = 30

// Number of cells a shape touches on an endless grid.
function cellCount(shape, size) {
  return SHAPES[shape].offsets(size, { dx: 1, dy: 0 }).length
}

// The sizes of a shape side by side, at one scale; a shape that starts from the
// attacker also shows itself on a diagonal.
function ShapeSizes({ shape, labels }) {
  const { anchor, sizes } = SHAPES[shape]
  const figures = sizes.map((size) => ({ key: size, size, title: plural(labels.shapes[shape].size, size), detail: plural(labels.cells, cellCount(shape, size)) }))
  if (anchor === "origin") figures.push({ key: "diagonal", size: sizes[0], direction: "ne", title: labels.diagonal, detail: plural(labels.cells, cellCount(shape, sizes[0])) })
  return (
    <ul className="zone-sizes">
      {figures.map(({ key, size, direction, title, detail }) => (
        <li key={key} className="zone-sizes__item">
          <span className="zone-sizes__glyph"><ZoneGlyph shape={shape} size={size} direction={direction} side={7} /></span>
          <span className="zone-sizes__title">{title}</span>
          <span className="zone-sizes__detail">{detail}</span>
        </li>
      ))}
    </ul>
  )
}

// The attack of a scene; its cells were computed by the server.
const zoneOf = ({ cells, ...scene }) => resolveZone({ ...scene, touched: () => cells.map(toCell) })

function ShapeCard({ scene, labels }) {
  const { shape, origin, map, tokens } = scene
  const text = labels.shapes[shape]
  return (
    <li className="zone-card ds-card">
      <ZoneBoard map={map} tokens={tokens} zone={zoneOf(scene)} side={CARD_CELL} origin={origin} />
      <div className="zone-card__body">
        <h2 className="zone-card__name">{text.name}</h2>
        <p className="zone-card__family">{labels.families[SHAPES[shape].anchor].title}</p>
        <p>{text.rule}</p>
        <p className="zone-card__usage"><strong>{labels.usage}</strong> {text.usage}</p>
        <ShapeSizes shape={shape} labels={labels} />
      </div>
    </li>
  )
}

// The two ways to aim: on a cell within range, or towards a direction.
function Families({ families }) {
  return (
    <dl className="zone-families">
      {Object.entries(families).map(([anchor, { title, text }]) => (
        <div key={anchor} className="zone-families__item">
          <dt>{title}</dt>
          <dd>{text}</dd>
        </div>
      ))}
    </dl>
  )
}

// The same radius read strictly (a square) and as proposed (rounded).
function CircleComparison({ comparison, labels }) {
  const { map, origin: centre, size } = comparison
  const rounded = zoneOf(comparison)
  const variants = [
    { key: "strict", zone: { ...rounded, cells: cellsInRange(centre, size) } },
    { key: "rounded", zone: rounded },
  ]
  return (
    <div className="zone-compare">
      {variants.map(({ key, zone }) => (
        <figure key={key} className="zone-compare__figure">
          <ZoneBoard map={map} tokens={[]} zone={zone} side={NOTE_CELL} origin={centre} />
          <figcaption><strong>{labels.circle_note[key]}</strong> {plural(labels.cells, zone.cells.length)}</figcaption>
        </figure>
      ))}
    </div>
  )
}

// The same attacks on open ground and next to a wall, which stops the effect.
function WallNote({ walls, labels }) {
  return (
    <section className="zone-note zone-note--walls ds-card" aria-labelledby="zone-wall-title">
      <div className="zone-note__text">
        <h2 id="zone-wall-title">{labels.wall_note.title}</h2>
        {labels.wall_note.paragraphs.map((paragraph) => <p key={paragraph}>{paragraph}</p>)}
      </div>
      <div className="zone-compare">
        {walls.map((scene) => (
          <figure key={scene.caption} className="zone-compare__figure">
            <ZoneBoard map={scene.map} tokens={scene.tokens} zone={zoneOf(scene)} side={NOTE_CELL} origin={scene.origin} />
            <figcaption><strong>{labels.wall_note[scene.caption]}</strong> {plural(labels.cells, scene.cells.length)}</figcaption>
          </figure>
        ))}
      </div>
    </section>
  )
}

// Every shape side by side, then the choices behind them.
export default function ZoneOverview({ scenes, walls, comparison, labels }) {
  return (
    <main className="zone-lab">
      <header className="zone-lab__header">
        <h1>{labels.title}</h1>
        <p>{labels.intro}</p>
      </header>
      <Families families={labels.families} />
      <ul className="zone-cards" aria-label={labels.title}>
        {scenes.map((scene) => <ShapeCard key={scene.shape} scene={scene} labels={labels} />)}
      </ul>
      <WallNote walls={walls} labels={labels} />
      <section className="zone-note ds-card" aria-labelledby="zone-note-title">
        <div className="zone-note__text">
          <h2 id="zone-note-title">{labels.circle_note.title}</h2>
          {labels.circle_note.paragraphs.map((paragraph) => <p key={paragraph}>{paragraph}</p>)}
          <h3>{labels.cone_note.title}</h3>
          <p>{labels.cone_note.text}</p>
        </div>
        <CircleComparison comparison={comparison} labels={labels} />
      </section>
    </main>
  )
}

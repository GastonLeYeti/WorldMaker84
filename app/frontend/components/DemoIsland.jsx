import { Layer, Rect, Stage, Text } from "react-konva"
import { useDemoChannel } from "./useDemoChannel"

const STAGE_SIZE = { width: 320, height: 160 }

// Canvas drawing cannot use CSS variables directly: read the design system
// token from the document (empty string when the stylesheet is not loaded).
function cssToken(name) {
  return getComputedStyle(document.documentElement).getPropertyValue(name).trim()
}

// Demonstration island: a react-konva canvas plus the status of the cable
// channel. It carries no business logic; it only proves that the island is
// mounted, drawn and wired to Action Cable. +labels+ come from the Rails view
// (texts live in config/locales).
export default function DemoIsland({ labels, createCable }) {
  const { status, message } = useDemoChannel(createCable)

  return (
    <section aria-label={labels.canvas_label}>
      <Stage width={STAGE_SIZE.width} height={STAGE_SIZE.height}>
        <Layer>
          <Rect x={10} y={10} width={STAGE_SIZE.width - 20} height={STAGE_SIZE.height - 20} fill={cssToken("--color-surface-2")} />
          <Text x={24} y={24} text={message ?? "..."} fill={cssToken("--color-ink")} fontSize={18} />
        </Layer>
      </Stage>
      <p role="status">{labels.status[status]}</p>
      {message && <p>{labels.last_message.replace("%{message}", message)}</p>}
    </section>
  )
}

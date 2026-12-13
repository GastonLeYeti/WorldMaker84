import Icon from "./Icon"

// Moon blue dashed badge: what only the game master sees. The React twin of
// SecretBadgeComponent. The server decides whether it is rendered at all.
export default function SecretBadge({ labels }) {
  return (
    <span className="ds-secret-badge">
      <Icon name="eye_off" />
      <span>{labels.label}</span>
      <span className="ds-visually-hidden">, {labels.audience}</span>
    </span>
  )
}

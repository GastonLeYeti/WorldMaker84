import paths from "../../lib/icon_paths.json"
import { fill } from "../../lib/fill"
import { usePresence } from "./usePresence"

// Pawn of a member: a disc and an initial, dashed when offline (the server
// view draws the same, PawnComponent). Decorative: the state is written next to it.
function Pawn({ name, online }) {
  return (
    <svg className={`ds-pawn ds-pawn--player${online ? "" : " ds-pawn--offline"}`} viewBox="-24 -24 48 48" width="36" height="36" aria-hidden="true" focusable="false">
      <circle cx="0" cy="0" r="20" className="ds-pawn__body" />
      <text x="0" y="0" className="ds-pawn__initial">{name.slice(0, 1).toUpperCase()}</text>
    </svg>
  )
}

function TvChip({ label }) {
  return (
    <span className="ds-chip ds-chip--success">
      <svg className="ds-icon" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true" focusable="false">
        {paths.tv.map((d) => <path key={d} d={d} />)}
      </svg>
      {label}
    </span>
  )
}

// Stack of the table's pawns in the party bar, live: full when the member is
// connected, dashed when offline. "TV connectée" is for the game master only.
// Receive only: the server decides who is online. The page hands over the presence it
// rendered, so the stack does not blink when the island mounts.
export default function PresenceIsland({ partyId, role, labels, initialPresence, createCable }) {
  const presence = usePresence(partyId, createCable, initialPresence)
  if (!presence) return null

  return (
    <div className="ds-presence">
      <ul className="ds-presence__stack" aria-label={labels.title}>
        {presence.members.map((member) => (
          <li key={member.pseudo} className={`ds-presence__item ds-presence__item--${member.online ? "online" : "offline"}`}>
            <Pawn name={member.pseudo} online={member.online} />
            <span className="ds-visually-hidden">{fill(member.online ? labels.online : labels.offline, { name: member.pseudo })}</span>
          </li>
        ))}
      </ul>
      {role === "gm" && presence.tv_connected === true && <TvChip label={labels.tv_connected} />}
    </div>
  )
}

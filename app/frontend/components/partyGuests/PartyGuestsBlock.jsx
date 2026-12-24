import { useEffect, useMemo, useRef } from "react"
import { fill } from "../../lib/fill"
import { partyGuestRequests } from "../../lib/partyGuestRequests"
import { useSlide } from "../../lib/useSlide"
import InviteForm from "./InviteForm"
import PartyCodePanel from "./PartyCodePanel"
import PeopleSection from "./PeopleSection"
import { usePartyGuests } from "./usePartyGuests"

const FULL_ID = "party-guests-full"

// Heading, seats taken by the players, and what fills a seat, in words.
function Seats({ players, full, closed, labels }) {
  const count = fill(labels.count, players)
  return (
    <header className="party-guests__header">
      <div className="party-tab__section-head">
        <h2 id="party-guests-title" className="party-tab__section-title">{labels.title}</h2>
        <p className="party-tab__count ds-tabular">{count}</p>
      </div>
      <div className="ds-progress" aria-hidden="true">
        <span className="ds-progress__fill party-guests__seats" style={{ inlineSize: `${(players.count / players.max) * 100}%` }} />
      </div>
      <p className="party-guests__hint">{labels.seats}</p>
      {closed && <p className="party-guests__reason">{labels.closed}</p>}
      {full && !closed && <p id={FULL_ID} className="party-guests__reason">{fill(labels.full, players)}</p>}
    </header>
  )
}

// Keeps the serialized props of the mount point in step with the lists: Turbo
// may restore the page from its cache and mount the island again from them.
function useFreshProps(root, prepared, pending) {
  useEffect(() => {
    const mount = root.current?.closest("[data-island]")
    if (!mount) return
    mount.dataset.islandProps = JSON.stringify({ ...JSON.parse(mount.dataset.islandProps), prepared, pending })
  }, [root, prepared, pending])
}

// « Joueurs et invitations » block of the game master's Partie tab: invite by
// readable identifier, send or drop the list prepared at the creation, revoke
// a pending invitation, share the party code. The server decides everything;
// accounts only carry a pseudo and a readable identifier. Only the players who
// joined take a seat, a pending invitation holds none.
export default function PartyGuestsBlock({ partyId, closed = false, players, prepared: initialPrepared, pending: initialPending, labels }) {
  const requests = useMemo(() => partyGuestRequests(partyId), [partyId])
  const headings = { prepared: useRef(null), pending: useRef(null) }
  const guests = usePartyGuests({
    prepared: initialPrepared, pending: initialPending, labels, requests,
    onLeave: (section) => headings[section].current?.focus(),
  })
  const root = useSlide()
  useFreshProps(root, guests.prepared, guests.pending)
  const full = players.count >= players.max

  // aria-label starts with the visible word and names the person.
  const button = (text, name, person, variant, onClick, disabled = false) => (
    <button type="button" className={`ds-button ds-button--${variant}`} aria-label={fill(name, person)} disabled={disabled}
      aria-describedby={disabled ? FULL_ID : undefined} onClick={() => onClick(person)}>{text}</button>
  )

  return (
    <div className="party-guests" ref={root}>
      <Seats players={players} full={full} closed={closed} labels={labels} />
      {!closed && (
        <>
          <InviteForm labels={labels} disabled={full} fullId={FULL_ID} onInvite={guests.inviteTyped} />
          {initialPrepared.length > 0 && (
            <PeopleSection id="party-guests-prepared" title={labels.prepared_title} hint={labels.prepared_hint} empty={labels.prepared_empty}
              people={guests.prepared} headingRef={headings.prepared} feedback={guests.feedback.prepared}
              renderActions={(person) => (
                <>
                  <span className="ds-chip">{labels.not_invited}</span>
                  {button(labels.remove, labels.remove_person, person, "tertiary", guests.removePrepared)}
                  {button(labels.invite, labels.invite_person, person, "secondary", guests.invitePrepared, full)}
                </>
              )} />
          )}
          <PeopleSection id="party-guests-pending" title={labels.pending_title} empty={labels.pending_empty}
            people={guests.pending} headingRef={headings.pending} feedback={guests.feedback.pending}
            renderActions={(person) => button(labels.revoke, labels.revoke_person, person, "tertiary", guests.revoke)} />
          <PartyCodePanel labels={labels} requests={requests} />
        </>
      )}
    </div>
  )
}

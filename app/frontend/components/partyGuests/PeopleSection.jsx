import Feedback from "./Feedback"

// One person: pseudo and readable identifier, then the actions of the list.
function PersonRow({ person, children }) {
  return (
    <li className="ds-list-row" data-slide={`person-${person.readable_id}`}>
      <div>
        <div className="ds-list-row__title">{person.pseudo}</div>
        <div className="ds-list-row__detail ds-tabular">{person.readable_id}</div>
      </div>
      <div className="party-guests__row-actions">{children}</div>
    </li>
  )
}

// A titled list of people (prepared list, pending invitations). The heading
// can receive the focus: the button of a row disappears with its row.
export default function PeopleSection({ id, title, hint, empty, people, headingRef, feedback, renderActions }) {
  return (
    <section className="party-guests__section" aria-labelledby={id}>
      <div className="party-guests__section-head" data-slide={id}>
        <h3 id={id} ref={headingRef} tabIndex={-1} className="party-guests__section-title">{title}</h3>
        {hint && people.length > 0 && <p className="party-guests__hint">{hint}</p>}
        {people.length === 0 && <p className="party-guests__hint">{empty}</p>}
        <Feedback {...feedback} />
      </div>
      {people.length > 0 && (
        <ul className="ds-list" aria-labelledby={id}>
          {people.map((person) => (
            <PersonRow key={person.readable_id} person={person}>{renderActions(person)}</PersonRow>
          ))}
        </ul>
      )}
    </section>
  )
}

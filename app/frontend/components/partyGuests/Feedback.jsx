// The two live regions of a section: always in the page, empty when there is
// nothing to say, so that assistive technologies announce every change.
export default function Feedback({ notice = "", failure = "", failureId }) {
  return (
    <>
      <p className="party-guests__notice" role="status">{notice}</p>
      <p id={failureId} className="party-guests__failure" role="alert">{failure}</p>
    </>
  )
}

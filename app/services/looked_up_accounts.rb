# Readable identifiers the signed-in account has found through the rate limited
# lookup (AccountLookupsController), kept in its session. The step « Joueurs »
# receives its guest list in the address: it names a person only when this
# session has already found that identifier, so that the page is never a way
# around the rate limit of the lookup.
class LookedUpAccounts
  KEY = "looked_up_accounts".freeze
  # Enough for a full list and its hesitations, small enough for the cookie.
  LIMIT = 30

  def initialize(session)
    @session = session
  end

  def remember(readable_id)
    @session[KEY] = (known - [ readable_id ]).push(readable_id).last(LIMIT)
  end

  # Existing accounts among +readable_ids+ already found by this session, in the
  # order given.
  def accounts(readable_ids)
    found = User.where(deleted_at: nil, readable_id: readable_ids & known).index_by(&:readable_id)
    readable_ids.uniq.filter_map { |readable_id| found[readable_id] }
  end

  private

  def known = Array(@session[KEY])
end

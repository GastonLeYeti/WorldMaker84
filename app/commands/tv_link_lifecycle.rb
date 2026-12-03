# Commands of the TV link of a party: open (or replace), cut, extend. Every
# command keeps the single-active-link invariant, closes the screen
# connections of a link that stops being valid and schedules the jobs of the
# new deadline. Callers authorize the game master before calling.
class TvLinkLifecycle
  Result = Struct.new(:link, :secret, keyword_init: true)

  def initialize(party, clock: Time)
    @party = party
    @clock = clock
  end

  # Revokes the current link (if any) and creates a new one; returns the new
  # link with its secret, which is never readable again.
  def open
    secret = TvLink.generate_secret
    revoked = nil
    link = TvLink.transaction do
      revoked = revoke_current
      TvLink.create!(party: @party, secret_digest: TvLink.digest_of(secret), expires_at: now + TvLink::LIFETIME)
    end
    # After the commit: a screen reconnecting with the old secret meanwhile
    # would still find it usable.
    disconnect_screens(revoked)
    TvLinkSchedule.plan(link)
    Result.new(link: link, secret: secret)
  end

  # Revokes the current link; returns false when there was none.
  def cut
    revoked = revoke_current
    disconnect_screens(revoked)
    revoked.any?
  end

  # The usable link of the party, or nil. Read-only: the secret is never
  # recoverable from it.
  def current
    current_links.first
  end

  # Adds the extension to the deadline of the current link and reschedules its
  # jobs, then tells the screens and the game master; returns the link, or nil
  # when there is none.
  def extend_lifetime
    link = TvLink.transaction do
      current = current_links.lock.first
      next nil if current.nil?

      current.update!(expires_at: current.expires_at + TvLink::EXTENSION)
      TvLinkSchedule.plan(current)
      current
    end
    TvLinkSchedule.announce_extension(link) unless link.nil?
    link
  end

  private

  def now = @clock.current

  def current_links = TvLink.usable(now).where(party_id: @party.id)

  # Revokes every non-revoked link of the party (an expired one included, so
  # that the unique index leaves room); returns the usable ones, whose screens
  # the caller closes once the revocation is committed.
  def revoke_current
    links = TvLink.transaction do
      TvLink.where(party_id: @party.id, revoked_at: nil).lock.to_a.each { |link| link.update!(revoked_at: now) }
    end
    links.select { |link| link.expires_at > now }
  end

  def disconnect_screens(links)
    links.each { |link| TvLinkSchedule.disconnect(link) }
  end
end

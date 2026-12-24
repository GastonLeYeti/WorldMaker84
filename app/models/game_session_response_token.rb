# Answer link of a session e-mail: authorizes one thing only, recording the
# answer it proposes ("present" or "absent") for its session and its member,
# once, before the session starts. It opens no session and grants nothing else.
#
# Every issue creates a distinct link. The secret is drawn from SecureRandom and
# returned once; only its SHA-256 digest is stored, and the digest found in the
# database is compared again in constant time.
class GameSessionResponseToken < ApplicationRecord
  SECRET_BYTES = 32
  SECRET_FORMAT = /\A[A-Za-z0-9_-]{43}\z/

  belongs_to :game_session
  belongs_to :party_membership

  # "maybe" is answered in the application only: a link never proposes it.
  enum :status, { present: "present", absent: "absent" }, prefix: true, validate: true

  validates :token_digest, :expires_at, presence: true
  validate :member_of_the_session_party
  validate :session_not_started, on: :create

  # Links not consumed and not expired at +now+, whose session has not started
  # (a session moved earlier shortens its links too).
  scope :usable, lambda { |now = Time.current|
    joins(:game_session).where(consumed_at: nil)
                        .where("game_session_response_tokens.expires_at > :now AND game_sessions.starts_at > :now", now: now)
  }

  # Issues a new link for +party_membership+ to answer +status+ to
  # +game_session+; returns its secret (String), never readable again. Raises
  # ArgumentError for any status but "present" / "absent", and
  # ActiveRecord::RecordInvalid when the member is not of the session's party or
  # the session has started.
  def self.issue(game_session:, party_membership:, status:)
    raise ArgumentError, "a link proposes present or absent only, not #{status.inspect}" unless statuses.key?(status.to_s)

    secret = SecureRandom.urlsafe_base64(SECRET_BYTES)
    create!(game_session: game_session, party_membership: party_membership, status: status.to_s,
            token_digest: digest_of(secret), expires_at: game_session.starts_at)
    secret
  end

  # Hex SHA-256 of +secret+: the secret is random and long, a fast hash is enough.
  def self.digest_of(secret) = Digest::SHA256.hexdigest(secret.to_s)

  # The usable link whose secret is +secret+, or nil. A malformed secret never
  # reaches the database; the stored digest is compared in constant time.
  def self.find_usable(secret, now = Time.current)
    return nil unless secret.is_a?(String) && secret.match?(SECRET_FORMAT)

    digest = digest_of(secret)
    candidate = usable(now).find_by(token_digest: digest)
    candidate if candidate && ActiveSupport::SecurityUtils.secure_compare(candidate.token_digest, digest)
  end

  # Consumes the link of +secret+ and records its answer, atomically; returns
  # the recorded status, or nil when the link is unknown, forged, expired,
  # consumed or orphan (the caller answers all of these the same way). Two
  # concurrent presentations of one link record a single answer.
  def self.redeem(secret, now = Time.current)
    link = find_usable(secret, now)
    return nil if link.nil?

    transaction do
      # Lock order, everywhere: the session first, then its links and answers.
      # A shared lock makes a cancellation or a reschedule wait, or be waited
      # for; a key share lock would let a reschedule through.
      game_session = GameSession.lock("FOR SHARE").find_by(id: link.game_session_id)
      raise ActiveRecord::Rollback unless game_session && link.claim(now)

      recorded = AttendanceAnswer.record(game_session: game_session, party_membership: link.party_membership,
                                         status: link.status, now: now)
      raise ActiveRecord::Rollback if recorded.nil?

      recorded
    end
  end

  # Marks the link consumed unless another request did it first; true when this
  # call consumed it.
  def claim(now)
    self.class.where(id: id, consumed_at: nil).update_all(consumed_at: now, updated_at: now) == 1
  end

  private

  def member_of_the_session_party
    return if game_session.nil? || party_membership.nil?

    errors.add(:party_membership, :other_party) unless party_membership.party_id == game_session.party_id
  end

  def session_not_started
    errors.add(:game_session, :started) if game_session&.started?
  end
end

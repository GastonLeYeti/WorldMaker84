# Secret URL granting read-only access to the TV screen of one party. Only the
# SHA-256 digest of the secret is stored; the secret itself is returned once,
# when the link is created. At most one link per party is not revoked (partial
# unique index); a link is usable while it is neither revoked nor expired and
# its party is not closed (even if revoking it failed when the party closed).
class TvLink < ApplicationRecord
  SECRET_LENGTH = 40
  SECRET_FORMAT = /\A[A-Za-z0-9]{32,}\z/
  LIFETIME = 12.hours
  EXTENSION = 6.hours
  WARNING_LEAD = 1.hour

  belongs_to :party

  validates :secret_digest, :expires_at, presence: true

  # Links neither revoked nor expired at +now+, whose party is still open.
  scope :usable, lambda { |now = Time.current|
    where(revoked_at: nil).where("expires_at > ?", now).where(party_id: Party.not_closed.select(:id))
  }

  # Hex SHA-256 of +secret+. The secret is random and long, so a fast hash is
  # enough to keep it out of the database.
  def self.digest_of(secret) = Digest::SHA256.hexdigest(secret.to_s)

  def self.generate_secret = SecureRandom.alphanumeric(SECRET_LENGTH)

  # The usable link whose secret is +secret+, or nil. A malformed secret never
  # reaches the database; the digest is compared in constant time.
  def self.find_usable_by_secret(secret)
    return nil unless secret.is_a?(String) && secret.match?(SECRET_FORMAT)

    digest = digest_of(secret)
    candidate = usable.find_by(secret_digest: digest)
    candidate if candidate && ActiveSupport::SecurityUtils.secure_compare(candidate.secret_digest, digest)
  end

  def usable?(now = Time.current) = revoked_at.nil? && expires_at > now

  # Date and name in the URL are decorative: only the secret authorizes.
  def slug_for(secret)
    "#{created_at.to_date.iso8601}-#{party.name.parameterize.presence || 'partie'}-#{secret}"
  end
end

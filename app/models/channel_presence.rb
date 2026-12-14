# One open channel subscription of a party: a browser tab of a member
# (kind "party") or a TV screen (kind "tv", no account). Read and written
# through PartyPresence only.
class ChannelPresence < ApplicationRecord
  KINDS = %w[party tv].freeze

  belongs_to :party
  belongs_to :user, optional: true

  validates :kind, inclusion: { in: KINDS }
  validates :connection_key, presence: true, uniqueness: true
  validates :expires_at, presence: true

  scope :live, -> { where(expires_at: Time.current..) }
  scope :expired, -> { where(expires_at: ...Time.current) }
  scope :party_tabs, -> { where(kind: "party") }
  scope :screens, -> { where(kind: "tv") }
end

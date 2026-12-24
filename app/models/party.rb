# A role-playing campaign. Membership (and therefore the contextual role of
# an account) lives in PartyMembership, never on User.
class Party < ApplicationRecord
  # Nullable in the database (rows predating the attachment); required by the
  # model on creation and whenever the reference changes.
  belongs_to :universe, optional: true
  has_many :party_memberships, dependent: :restrict_with_error
  has_many :game_sessions, dependent: :restrict_with_error
  has_many :characters, dependent: :restrict_with_error
  has_one :map_state, dependent: :restrict_with_error
  has_many :combats, dependent: :restrict_with_error
  # Guest list prepared at the creation: a plain list, read by the game master only.
  has_many :prepared_invitees, class_name: "PartyPreparedInvitee", dependent: :delete_all
  has_many :prepared_invitee_accounts, through: :prepared_invitees, source: :user

  # Generation status, written by the server only (generation jobs): it is
  # never part of a request whitelist. Stored as text, checked in the database.
  enum :status, { generating: "generating", ready: "ready", failed: "failed" }, validate: true

  # Size chosen at creation: the number of NPCs the generation produces.
  NPC_COUNTS = { "small" => 10, "medium" => 30, "large" => 50 }.freeze
  enum :size, NPC_COUNTS.keys.index_by(&:itself), prefix: true, validate: true

  # Default number of elements drawn per section of the referential.
  DEFAULT_DRAW = 50

  # Technical bound of a number drawn per section, far above the size of a
  # referential; "all of them" (NULL) stays available beyond it.
  MAX_DRAW = 1000

  # Longest name of a party, in characters; mirrored by the
  # parties_name_max_length CHECK constraint.
  NAME_MAX_LENGTH = 80

  # Technical bound of the pitch, in characters: wide enough for a detailed
  # pitch (about 3,000 words, several pages), it only caps the size of the
  # stored text and of the input sent to the generation. Not a functional
  # limit; mirrored by the parties_pitch_max_length CHECK constraint.
  PITCH_MAX_LENGTH = 20_000

  validates :name, presence: true, length: { maximum: NAME_MAX_LENGTH }
  # PostgreSQL text cannot hold a null byte: refused here rather than raised by
  # the database.
  validates :name, :pitch, format: { without: /\0/, allow_blank: true }
  # Elements drawn per section; NULL stands for "all of them".
  validates :weapons_count, :creatures_count, allow_nil: true, numericality: {
    only_integer: true, greater_than_or_equal_to: 0, less_than_or_equal_to: MAX_DRAW
  }
  validates :universe, presence: true, if: -> { new_record? || universe_id_changed? }
  # The pitch is free text: empty, NULL or foreign to the genre of the universe
  # are all accepted; only its size is bounded.
  validates :pitch, length: { maximum: PITCH_MAX_LENGTH, message: ->(*) { I18n.t("parties.pitch.errors.too_long") } }
  validate :closing_is_final, on: :update
  validate :pitch_publication_is_final, on: :update

  # Parties led by +user+ that are not closed ("active" for the account deletion).
  scope :active_led_by, ->(user) { not_closed.merge(led_by(user)) }
  # Closed parties +user+ belongs to, in any role (the "Archives").
  scope :archived_for, ->(user) { closed.member_of(user) }
  # Parties +user+ belongs to that are not closed.
  scope :in_progress_for, ->(user) { not_closed.member_of(user) }

  scope :not_closed, -> { where(closed_at: nil) }
  scope :closed, -> { where.not(closed_at: nil) }
  scope :member_of, ->(user) { where(id: PartyMembership.where(user_id: user.id).select(:party_id)) }
  scope :led_by, ->(user) { where(id: PartyMembership.gm.where(user_id: user.id).select(:party_id)) }

  # Number of NPCs generated for the size of the party.
  def npc_count = NPC_COUNTS.fetch(size)

  # Weapons drawn by the generation: an Integer, or :all.
  def weapons_draw = weapons_count.nil? ? :all : weapons_count

  # Creatures drawn by the generation: an Integer, or :all.
  def creatures_draw = creatures_count.nil? ? :all : creatures_count

  # A party is closed once and for all: it is read-only from then on.
  def closed? = closed_at.present?

  # Closes the party at the current time (UTC). Only a "ready" party that is
  # still open is closed; the check and the write are one atomic statement, so
  # two concurrent requests cannot both succeed. Closing revokes the TV link
  # and disconnects the screens, and revokes the active shareable code, in the
  # same transaction as the closing. Returns whether it closed.
  def close
    return false unless close_and_revoke_code


    reload
    TvLinkLifecycle.new(self).cut
    true
  end

  # Whether the game master ever published the pitch. The published version
  # (published_pitch, stamped with pitch_published_at) is the only pitch the
  # players read; the draft (pitch) stays the game master's.
  def pitch_published? = pitch_published_at.present?

  # French display label of the generation status (config/locales/fr.yml).
  def status_label
    I18n.t("activerecord.attributes.party.statuses.#{status}")
  end

  # Role key ("gm" or "player") of +user+ in this party, or nil when the
  # account is not a member.
  def role_of(user)
    return nil if user.nil?

    party_memberships.find_by(user_id: user.id)&.role
  end

  private

  # Atomic closing: the conditional UPDATE decides, the code is revoked in the
  # same transaction only when this call is the one that closed the party.
  def close_and_revoke_code
    transaction do
      closed = self.class.where(id: id, closed_at: nil, status: "ready").update_all(closed_at: Time.current) == 1
      PartyInvitation.revoke_pending_codes(self) if closed
      closed
    end
  end

  # Publication is final: once published, the published version can be
  # replaced by a new publication but never removed.
  def pitch_publication_is_final
    return if pitch_published_at_in_database.nil?

    errors.add(:published_pitch, :frozen) if published_pitch.nil? || pitch_published_at.nil?
  end

  # The closing date can neither be removed nor moved once set.
  def closing_is_final
    errors.add(:closed_at, :frozen) if closed_at_in_database.present? && closed_at_changed?
  end
end

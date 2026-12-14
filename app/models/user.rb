# Application account. Authentication modules are listed explicitly: adding
# one (lockable, confirmable...) is a deliberate decision, not a default.
class User < ApplicationRecord
  # Attempts at drawing a free readable identifier before giving up.
  MAX_READABLE_ID_DRAWS = 50

  devise :database_authenticatable, :registerable,
         :recoverable, :rememberable, :validatable, :lockable

  THEME_PREFERENCES = %w[system light dark].freeze
  # Look of the account's dice, seen by the whole table (same lists as diceStyle.js).
  DICE_COLORS = %w[accent graphite ivory forest midnight blood amber violet].freeze
  DICE_FINISHES = %w[mat verre metal nacre].freeze

  has_many :party_memberships, dependent: :restrict_with_error
  has_many :notification_preferences, dependent: :delete_all

  normalizes :pseudo, with: ->(value) { value.to_s.strip }

  validates :pseudo, presence: true
  validates :theme_preference, inclusion: { in: THEME_PREFERENCES }
  validates :dice_color, inclusion: { in: DICE_COLORS }
  validates :dice_finish, inclusion: { in: DICE_FINISHES }

  # Value of <html data-theme> for this account: the stored choice (never an
  # unsaved or refused value), nil with "system" so that the colour scheme of the
  # device decides.
  def forced_theme
    stored = theme_preference_in_database
    stored if %w[light dark].include?(stored)
  end

  # The readable identifier is generated once, at creation, and never changes
  # (even when the pseudo does): any write after creation is refused.
  attr_readonly :readable_id
  before_validation :assign_readable_id, on: :create

  # Direct serialisation (as_json / to_json) is limited to the public
  # allow-list, whatever the caller asks: the e-mail and authentication
  # attributes can never leak through it. Show an account to a third party
  # with PublicAccountProjection.
  def serializable_hash(_options = nil)
    super(only: PublicAccountProjection::PUBLIC_ATTRIBUTES)
  end

  # Whether the account was deleted (anonymised) by its owner.
  def deleted? = deleted_at.present?

  # A deleted account never authenticates again, whatever credential is used
  # (password, remember-me cookie).
  def active_for_authentication?
    super && !deleted?
  end

  # Same answer as wrong credentials: a deleted account is not revealed.
  def inactive_message
    deleted? ? :invalid : super
  end

  # Whether e-mails of the notification +category+ (a key of
  # NotificationPreference.categories) are sent to this account. A category
  # without a stored setting is enabled.
  def notification_enabled?(category)
    key = category.to_s
    raise ArgumentError, "unknown notification category: #{key}" unless NotificationPreference.categories.key?(key)

    notification_preferences.find_by(category: key)&.enabled != false
  end

  private

  # Always overwrites whatever was assigned: the value is never client-supplied.
  # The unique index remains the final guarantee against a concurrent draw.
  def assign_readable_id
    return if pseudo.blank?

    self.readable_id = draw_free_readable_id
  end

  def draw_free_readable_id
    MAX_READABLE_ID_DRAWS.times do
      candidate = ReadableId.build(pseudo)
      return candidate unless User.exists?(readable_id: candidate)
    end
    raise "no free readable identifier left for prefix #{ReadableId.prefix(pseudo)}"
  end
end

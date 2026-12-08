# Deletion of an account by its owner. The account is anonymised, never
# removed: the e-mail, the pseudo and the password are replaced, personal
# settings and pending e-mail answer links are erased, while the row, its
# readable identifier (reserved for good) and its memberships as a player stay.
#
# Refused without the exact confirmation word, and while the account leads a
# party that is not closed (Party.active_led_by). Callers authorize the
# signed-in account and sign it out on success.
class AccountDeletion
  ANONYMOUS_EMAIL_DOMAIN = "deleted.invalid".freeze

  Result = Struct.new(:status) do
    def deleted? = status == :deleted
  end

  def initialize(user, clock: Time)
    @user = user
    @clock = clock
  end

  # +confirmation+ is the raw request value: anything but the exact word
  # (case, surrounding spaces, non-string) is refused. Returns a Result whose
  # status is :deleted, :not_confirmed or :leads_active_party.
  def call(confirmation)
    return Result.new(:not_confirmed) unless confirmed?(confirmation)

    User.transaction do
      @user.lock!
      next Result.new(:leads_active_party) if Party.active_led_by(@user).exists?

      erase_personal_data
      Result.new(:deleted)
    end
  end

  private

  def confirmed?(confirmation)
    confirmation.is_a?(String) && confirmation == I18n.t("accounts.deletion_confirmation_word")
  end

  def erase_personal_data
    revoke_answer_links
    @user.notification_preferences.delete_all
    @user.update_columns(anonymised_attributes)
  end

  # Answer links of the session e-mails sent to this account: credentials,
  # useless once nobody can read the mailbox.
  def revoke_answer_links
    GameSessionResponseToken.where(party_membership_id: @user.party_memberships.select(:id)).delete_all
  end

  # Every personal or authentication column is overwritten; the password is a
  # random secret nobody knows, so its hash matches no password.
  def anonymised_attributes
    now = @clock.now.utc
    {
      email: "#{SecureRandom.uuid}@#{ANONYMOUS_EMAIL_DOMAIN}",
      pseudo: I18n.t("accounts.deleted_pseudo"),
      encrypted_password: Devise::Encryptor.digest(User, SecureRandom.hex(32)),
      reset_password_token: nil, reset_password_sent_at: nil, remember_created_at: nil,
      failed_attempts: 0, locked_at: nil, deleted_at: now, updated_at: now
    }
  end
end

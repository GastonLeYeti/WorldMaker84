# Profile of the signed-in account: shows the pseudo and the readable
# identifier, lets the owner change the pseudo, the e-mail and the password,
# and delete (anonymise) the account.
# The account is always `current_user`: there is no account identifier in the
# path or in the accepted parameters, and the readable identifier is never
# permitted (it is frozen at creation).
class ProfilesController < ApplicationController
  NON_CREDENTIAL_PARAMS = %i[pseudo theme_preference dice_color dice_finish].freeze
  CREDENTIAL_PARAMS = %i[email password password_confirmation current_password].freeze

  # Brute force protection of the current password (same budget as DeviseRateLimited):
  # PATCH and DELETE share one counter per IP address, and the 429 answer is
  # identical whether or not the password typed was right.
  rate_limit to: DeviseRateLimited::LIMIT, within: DeviseRateLimited::PERIOD,
             by: -> { request.remote_ip }, only: %i[update destroy],
             store: Rails.cache, name: "profile-credentials", scope: "profile-credentials",
             with: -> { render plain: t("profiles.throttled"), status: :too_many_requests }

  before_action :authorize_profile
  helper_method :leads_active_party?

  def show
  end

  def update
    if update_account
      bypass_sign_in(current_user) # a new password rotates the session salt
      redirect_to profile_path, notice: t(".updated")
    else
      render :show, status: :unprocessable_content
    end
  end

  # DELETE /profil: deletes the signed-in account (never another one: no
  # account parameter is read). AccountDeletion checks the confirmation word
  # and refuses while the account leads a party that is not closed.
  def destroy
    result = AccountDeletion.new(current_user).call(params[:deletion_confirmation])
    return refuse_deletion(result.status) unless result.deleted?

    sign_out(current_user)
    redirect_to "/", notice: t(".deleted")
  end

  private

  # Whether the deletion block shows the reason of the refusal instead of the
  # form: the account leads a party that is not closed.
  def leads_active_party?
    @leads_active_party = Party.active_led_by(current_user).exists? if @leads_active_party.nil?
    @leads_active_party
  end

  def refuse_deletion(status)
    @deletion_refusal = status
    render :show, status: :unprocessable_content
  end

  # Forced Pundit check on every action, on the page itself (no record).
  def authorize_profile
    authorize :profile
  end

  # Changing the e-mail or the password requires the current password
  # (Devise's update_with_password); the pseudo, the theme and the dice style do not.
  def update_account
    if credentials_change?
      current_user.update_with_password(account_params)
    else
      current_user.update(account_params.slice(*NON_CREDENTIAL_PARAMS.map(&:to_s)))
    end
  end

  def credentials_change?
    account_params[:password].present? ||
      (account_params.key?(:email) && account_params[:email] != current_user.email_was)
  end

  # Strict allow-list; `id`, `user_id` and `readable_id` are never read.
  def account_params
    @account_params ||= params.fetch(:user, {}).permit(*NON_CREDENTIAL_PARAMS, *CREDENTIAL_PARAMS)
  end
end

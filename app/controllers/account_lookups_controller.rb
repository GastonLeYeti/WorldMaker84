# Existence check of a readable identifier, for the step « Joueurs » of the
# creation of a party. Signed-in accounts only; an unknown and a deleted
# account give the very same answer. Rate limited per account against the
# enumeration of identifiers, like the nominative invitation. An account found
# is remembered in the session: the step « Joueurs » names nobody else.
class AccountLookupsController < ApplicationController
  rate_limit to: DeviseRateLimited::LIMIT, within: DeviseRateLimited::PERIOD,
             by: -> { current_user&.id }, store: Rails.cache,
             name: "account-lookup", scope: "account-lookup",
             with: -> { head :too_many_requests }

  # GET /account_lookup?readable_id=…
  def show
    authorize :account_lookup, :show?
    account = found_account
    return render(json: { error: I18n.t("account_lookup.errors.not_found") }, status: :not_found) if account.nil?

    LookedUpAccounts.new(session).remember(account.readable_id)
    render json: { account: PublicAccountProjection.call(account) }
  end

  private

  def found_account
    value = params[:readable_id]
    return unless value.is_a?(String) && value.present? && !value.include?("\0")

    User.where(deleted_at: nil).find_by(readable_id: value.strip.upcase)
  end
end

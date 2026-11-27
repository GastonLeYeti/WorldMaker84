# A signed-in account joins a party by entering its shareable code. The code
# comes in the body of a POST (never in a URL), the rate limit counts every
# entry per IP address and per account, and every refusal is one and the same
# answer. Outside the party scope: there is no party to load before the code
# designates one.
class PartyCodeJoinsController < ApplicationController
  include JoinPartyScreen

  # Enumeration guards: valid and invalid entries count alike. They run after
  # authentication, so a visitor never consumes them.
  rate_limit to: DeviseRateLimited::LIMIT, within: DeviseRateLimited::PERIOD,
             by: -> { request.remote_ip }, store: Rails.cache,
             name: "party-code-ip", scope: "party-code-ip",
             with: -> { render_rate_limited }
  rate_limit to: DeviseRateLimited::LIMIT, within: DeviseRateLimited::PERIOD,
             by: -> { current_user&.id }, store: Rails.cache,
             name: "party-code-user", scope: "party-code-user",
             with: -> { render_rate_limited }

  before_action :authorize_join

  # POST /parties/join
  def create
    membership = PartyCodeJoin.new(user: current_user, code: params[:code]).call
    return render_invalid if membership.nil?

    render_joined(membership)
  end

  private

  def authorize_join
    authorize PartyInvitation, :join?
  end

  # 429: written next to the code field on the screen, a bare status for JSON.
  def render_rate_limited
    respond_to do |format|
      format.json { head :too_many_requests }
      format.any { render_join_screen(status: :too_many_requests, code: params[:code], code_error: I18n.t("party_code.errors.rate_limited")) }
    end
  end

  def render_joined(membership)
    respond_to do |format|
      format.json do
        render json: { membership: { party_id: membership.party_id, role: membership.role } }, status: :created
      end
      format.html { redirect_to new_character_path(membership.party_id), notice: I18n.t("party_code.joined") }
      format.any { redirect_to DashboardController::PATH, notice: I18n.t("party_code.joined") }
    end
  end

  def render_invalid
    message = I18n.t("party_code.errors.invalid")
    respond_to do |format|
      format.json { render json: { error: message }, status: :unprocessable_content }
      format.html { render_join_screen(status: :unprocessable_content, code: params[:code], code_error: message) }
      format.any { render plain: message, status: :unprocessable_content }
    end
  end
end

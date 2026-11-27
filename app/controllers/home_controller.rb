# Public landing page served at the root. A signed-in user never sees it: the
# root sends them to the dashboard.
class HomeController < ApplicationController
  # Public on purpose: the landing shows no account data.
  skip_before_action :authenticate_user!
  # No resource is loaded or exposed.
  skip_after_action :verify_authorized

  before_action :redirect_signed_in_user

  def show
  end

  private

  def redirect_signed_in_user
    redirect_to DashboardController::PATH if user_signed_in?
  end
end

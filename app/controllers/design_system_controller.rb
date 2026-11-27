# Local-only demonstration of the design system components (routed in
# development and test, never in production: see config/routes.rb).
class DesignSystemController < ApplicationController
  # Public on purpose: the page shows no data, only static components, so that
  # Tests and reviews can inspect them without a functional screen.
  skip_before_action :authenticate_user!
  # No resource is loaded or exposed.
  skip_after_action :verify_authorized

  def show
  end
end

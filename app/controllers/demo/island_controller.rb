module Demo
  # Demonstration page of the React island, routed in development and test
  # only (config/routes.rb). It carries no business data.
  class IslandController < ApplicationController
    # Public on purpose: the page shows no data and exists to check the island
    # and the cable connection (which itself requires a signed-in user).
    skip_before_action :authenticate_user!
    # No resource is loaded or authorized on this page.
    skip_after_action :verify_authorized

    def show; end
  end
end

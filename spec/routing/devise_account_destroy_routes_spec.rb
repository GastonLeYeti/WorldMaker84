require "rails_helper"

# Acceptance (Trello Ru1jVJdL: "[Mise en service] Retirer la route Devise
# DELETE /users (suppression de compte brute, sans anonymisation)").
#
# Guard: the default Devise account cancellation (registrations#destroy and
# registrations#cancel) is never routed; the compliant account deletion lives
# in its own action (Trello RB1Hcgmv). Sign-up and account edition stay routed.
RSpec.describe "Devise account cancellation routes", type: :routing do
  forbidden_actions = %w[destroy cancel].freeze

  def registration_routes
    Rails.application.routes.routes.select { |route| route.defaults[:controller] == "devise/registrations" }
  end

  describe "criterion 2: given the application routes, when the devise/registrations routes are " \
           "listed, then no route leads to registrations#destroy nor registrations#cancel" do
    forbidden_actions.each do |action|
      it "declares no route to devise/registrations##{action}" do
        offending = registration_routes.select { |route| route.defaults[:action] == action }

        expect(offending.map { |route| "#{route.verb} #{route.path.spec}" }).to be_empty
      end
    end

    it "does not route DELETE /users" do
      expect(delete: "/users").not_to be_routable
    end

    it "does not route DELETE /users.json" do
      expect(delete: "/users.json").not_to be_routable
    end

    it "does not route GET /users/cancel" do
      expect(get: "/users/cancel").not_to route_to("devise/registrations#cancel")
    end

    it "defines no cancel_user_registration route helper" do
      expect(Rails.application.routes.named_routes.key?(:cancel_user_registration)).to be(false)
    end

    it "routes no other controller action to destroy a user account at /users" do
      offending = Rails.application.routes.routes.select do |route|
        route.verb.to_s.match?(/DELETE/) && route.path.spec.to_s.match?(%r{\A/users(\(\.:format\))?\z})
      end

      expect(offending.map { |route| route.defaults.slice(:controller, :action) }).to be_empty
    end
  end

  describe "criterion 3: sign-up and account edition routes are kept" do
    it "routes POST /users to devise/registrations#create" do
      expect(post: "/users").to route_to("devise/registrations#create")
    end

    it "routes GET /users/sign_up to devise/registrations#new" do
      expect(get: "/users/sign_up").to route_to("devise/registrations#new")
    end

    it "routes PATCH /users to devise/registrations#update" do
      expect(patch: "/users").to route_to("devise/registrations#update")
    end

    it "routes PUT /users to devise/registrations#update" do
      expect(put: "/users").to route_to("devise/registrations#update")
    end

    it "routes GET /users/edit to devise/registrations#edit" do
      expect(get: "/users/edit").to route_to("devise/registrations#edit")
    end
  end
end

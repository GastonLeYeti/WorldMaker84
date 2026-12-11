# Test-only routes and controller nested under /parties/:party_id, used to
# exercise the shared party loading mechanism on a real resource that already
# exists (PartyMembership). They are drawn per example and reloaded afterwards:
# the application itself has no such route.
#
# Contract asked of the developer (stated in the ticket comment): the concern
# `PartyScoped` (app/controllers/concerns/party_scoped.rb), once included in a
# controller routed under /parties/:party_id, provides:
# - a before_action that loads the party through Pundit's policy_scope(Party)
#   (404 when absent, foreign, or when the id is malformed) and authorizes
#   show? on it, so that ApplicationController's verifications are satisfied;
# - `party`: the loaded party;
# - `current_party_role`: the role key of current_user's membership in `party`
#   (same keys as PartyMembership.roles), read from PartyMembership only;
# - `party_scoped(model)`: the relation of `model` restricted to `party`.
module PartyProbeRoutes
  JSON_HEADERS = { "ACCEPT" => "application/json" }.freeze

  def define_party_probe_routes
    stub_const("ProbeMembershipsController", probe_controller_class)
    Rails.application.routes.draw do
      devise_for :users
      get "up" => "rails/health#show"
      # Routes the application layout links to once a user is signed in (common header).
      root "home#show"
      get DashboardController::PATH => "dashboard#show", as: :dashboard
      resource :profile, path: "profil", only: :show
      get "probe_csrf" => "probe_memberships#csrf"
      scope "/parties/:party_id" do
        resources :probe_memberships, only: %i[index show destroy]
      end
    end
  end

  def probe_controller_class
    Class.new(ApplicationController) do
      include PartyScoped

      skip_after_action :verify_authorized, only: :csrf
      skip_before_action :authenticate_user!, only: :csrf

      def csrf = render(inline: "<head><%= csrf_meta_tags %></head>", layout: false)

      def index = render_probe(ids: party_scoped(PartyMembership).pluck(:id))

      def show = render_probe(id: party_scoped(PartyMembership).find(params[:id]).id)

      # Game master only action: the policy decides, never the controller.
      def destroy
        authorize party, :update?
        party_scoped(PartyMembership).find(params[:id]).destroy!
        head :no_content
      end

      private

      def render_probe(payload)
        body = payload.merge(role: current_party_role.to_s, party_id: party.id)
        respond_to do |format|
          format.json { render json: body }
          format.html { render plain: body.to_json }
        end
      end
    end
  end

  def csrf_token
    get "/probe_csrf"
    response.body[/csrf-token" content="([^"]+)"/, 1]
  end

  def sign_in_account(account)
    token = csrf_token_from("/users/sign_in")
    post "/users/sign_in", params: { authenticity_token: token, user: { email: account.email, password: "correct horse battery staple" } }
  end

  def delete_with_token(path, format: :html)
    headers = { "X-CSRF-Token" => csrf_token }
    headers.merge!(JSON_HEADERS) if format == :json
    delete path, headers: headers
  end
end

RSpec.configure do |config|
  config.include RSpec::Rails::RequestExampleGroup, type: :party_loading
  config.include PartyProbeRoutes, type: :party_loading
end

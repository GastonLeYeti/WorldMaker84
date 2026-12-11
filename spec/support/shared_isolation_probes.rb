# Controllers and routes used to put the shared examples "une ressource
# cloisonnée à la partie" to the test. They exist in the suite only: the
# correct probe (ProbeMembershipsController, spec/support/party_probe_routes.rb)
# and three deliberately broken ones.
module SharedIsolationProbes
  def define_isolation_probes
    stub_const("VulnerableMembershipsController", unscoped_controller(load_party: false))
    stub_const("UnscopedChildMembershipsController", unscoped_controller(load_party: true))
    stub_const("MutatingRefusalController", mutating_refusal_controller)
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
        resources :vulnerable_memberships, only: %i[show destroy]
        resources :unscoped_child_memberships, only: %i[show destroy]
        resources :mutating_refusals, only: %i[destroy]
      end
    end
  end

  # IDOR: the child (or even the party) is found by its identifier alone.
  def unscoped_controller(load_party:)
    Class.new(ApplicationController) do
      include PartyScoped if load_party

      skip_after_action :verify_authorized

      def show = render_membership(PartyMembership.find(params[:id]))

      def destroy
        PartyMembership.find(params[:id]).destroy!
        head :no_content
      end

      private

      def render_membership(membership)
        respond_to do |format|
          format.json { render json: { id: membership.id } }
          format.html { render plain: membership.id.to_s }
        end
      end
    end
  end

  # Right status (404 for non members) but the mutation is executed anyway.
  def mutating_refusal_controller
    Class.new(ApplicationController) do
      skip_after_action :verify_authorized

      def destroy
        membership = PartyMembership.find(params[:id])
        allowed = Party.find(params[:party_id]).role_of(current_user).to_s.match?(/\A(gm|mj|game_master)\z/)
        membership.destroy!
        allowed ? head(:no_content) : render_not_found
      end
    end
  end
end

RSpec.configure { |config| config.include SharedIsolationProbes, type: :isolation_matrix }

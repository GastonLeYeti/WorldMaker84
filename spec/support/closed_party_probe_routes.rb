# Test-only controller and routes under /parties/:party_id used to check the
# generic read-only lock of a closed party (drawn per example, reloaded
# afterwards: the application itself has no such route). The probe actions
# mutate WITHOUT any check of their own: only the shared mechanism
# (PartyScoped) can refuse them.
module ClosedPartyProbeRoutes
  def define_closed_party_probe_routes
    stub_const("ClosedPartyProbeController", closed_party_probe_controller)
    Rails.application.routes.draw do
      devise_for :users
      get "up" => "rails/health#show"
      root "home#show"
      get DashboardController::PATH => "dashboard#show", as: :dashboard
      resource :profile, path: "profil", only: :show
      scope "/parties/:party_id" do
        resources :closed_party_probe, only: %i[show create update destroy]
      end
    end
  end

  def closed_party_probe_controller
    Class.new(ApplicationController) do
      include PartyScoped

      def show = render(plain: "read #{party.id}")

      def create
        FactoryBot.create(:party, name: "Born in #{party.name}")
        head :created
      end

      def update
        party.update!(name: "#{party.name} (renamed)")
        head :no_content
      end

      def destroy
        party.party_memberships.where(role: PartyMembership.roles.fetch("player")).destroy_all
        head :no_content
      end
    end
  end

  # What a mutation could change: names and number of parties, memberships.
  def probe_snapshot
    [ Party.order(:id).pluck(:id, :name), PartyMembership.count ]
  end
end

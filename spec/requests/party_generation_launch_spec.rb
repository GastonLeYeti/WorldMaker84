require "rails_helper"

# Acceptance (ticket "Lancement asynchrone de la génération d'une partie"):
# the creation of a party only enqueues the generation and answers at once.
# The party creation screen and route do not exist yet: the request is made on
# a test-only route (drawn per example, reloaded afterwards) that creates a
# party "en génération" and calls the entry point `PartyGeneration.launch`, as
# the real creation will. The contract is in
# spec/support/party_generation_job_helpers.rb.
RSpec.describe "Launch of the generation of a party", type: :request do
  include AccountsHelpers
  include PartyGenerationJobHelpers

  # Test-only controller: creates the party like the creation parcours will.
  def launch_probe_controller
    Class.new(ApplicationController) do
      skip_after_action :verify_authorized

      def create
        party = FactoryBot.create(:party, name: "Table asynchrone", status: Party.statuses.fetch("generating"))
        PartyMembership.create!(party: party, user: current_user, role: PartyMembership.roles.keys.find { |k| k.match?(/\A(gm|mj|game_master)\z/) })
        PartyGeneration.launch(party)
        render json: { id: party.id }, status: :created
      end
    end
  end

  around do |example|
    with_test_queue_adapter { with_forgery_protection { example.run } }
  end

  before do
    stub_const("LaunchProbeController", launch_probe_controller)
    Rails.application.routes.draw do
      devise_for :users
      root "home#show"
      get DashboardController::PATH => "dashboard#show", as: :dashboard
      resource :profile, path: "profil", only: :show
      post "probe_launch" => "launch_probe#create"
    end
  end

  after { Rails.application.reload_routes! }

  let(:account) { create(:user) }

  def csrf_token = csrf_token_from("/users/sign_in")

  def launch
    token = csrf_token
    post "/users/sign_in", params: { authenticity_token: token, user: { email: account.email, password: valid_password } }
    get "/users/edit"
    post "/probe_launch", headers: { "X-CSRF-Token" => response.body[/name="csrf-token" content="([^"]+)"/, 1] }
  end

  it "answers at once, with the party « en génération » and no generation executed in the request" do
    allow(PartyGeneration).to receive(:generate)

    launch

    expect(response).to have_http_status(:created)
    party = Party.find(response.parsed_body.fetch("id"))
    expect(party.status).to eq(Party.statuses.fetch("generating"))
    expect(PartyGeneration).not_to have_received(:generate)
  end

  it "enqueues exactly one generation job whose only argument is the identifier of the party" do
    expect { launch }.to have_enqueued_job(PartyGenerationJob).exactly(:once)

    party = Party.find(response.parsed_body.fetch("id"))
    expect(PartyGenerationJob).to have_been_enqueued.with(party.id)
  end

  it "does not notify the game master before the job has run" do
    launch

    expect(broadcasts_to(account)).to be_empty
  end

  it "settles the party only when the job is performed later, outside the request" do
    allow(PartyGeneration).to receive(:generate)
    launch
    party = Party.find(response.parsed_body.fetch("id"))

    PartyGenerationJob.perform_now(party.id)

    expect(party.reload.status).to eq(Party.statuses.fetch("ready"))
  end

  describe "no controller runs the generation itself" do
    it "never calls the generation or performs the job inline from app/controllers" do
      offenders = Dir[Rails.root.join("app/controllers/**/*.rb").to_s].select do |file|
        File.read(file).match?(/PartyGeneration\.generate|PartyGenerationJob\.perform_now|PartyGenerationJob\.new\b/)
      end

      expect(offenders).to be_empty, "generation executed in the request cycle by #{offenders.join(', ')}"
    end
  end
end

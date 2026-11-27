require "rails_helper"

# Acceptance: authentication required by default, explicit public exemptions
# (ticket "Mettre en place Pundit", criteria 6 and 7).
RSpec.describe "Default authentication", type: :request do
  include AccountsHelpers

  # Route added at test time so that the application does not need any
  # business route yet: it inherits straight from ApplicationController.
  before do
    stub_const("ProbeController", Class.new(ApplicationController) do
      cattr_accessor :executed, default: false

      def index
        self.class.executed = true
        render plain: "executed"
      end
    end)
    ProbeController.executed = false
    Rails.application.routes.draw do
      devise_for :users
      get "up" => "rails/health#show"
      get "probe" => "probe#index"
    end
  end

  after { Rails.application.reload_routes! }

  describe "a non-public application route called by an anonymous visitor" do
    it "redirects to the sign-in page in HTML" do
      get "/probe"

      expect(response).to redirect_to("/users/sign_in")
    end

    it "does not execute the action in HTML" do
      get "/probe"

      expect(ProbeController.executed).to be(false)
    end

    it "answers 401 in JSON" do
      get "/probe", headers: { "ACCEPT" => "application/json" }

      expect(response).to have_http_status(:unauthorized)
    end

    it "does not execute the action in JSON" do
      get "/probe", headers: { "ACCEPT" => "application/json" }

      expect(ProbeController.executed).to be(false)
    end
  end

  describe "public pages called by an anonymous visitor" do
    %w[/users/sign_in /users/sign_up /up].each do |path|
      it "serves #{path} with 200, without redirection nor Pundit verification error" do
        get path

        expect(response).to have_http_status(:ok)
      end
    end
  end
end

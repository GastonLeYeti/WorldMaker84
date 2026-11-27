require "rails_helper"

# Acceptance: forced authorization checks on every action (ticket "Mettre en
# place Pundit", criteria 1 and 2). The anonymous controller stands for a test
# controller that forgets to authorize.
RSpec.describe ApplicationController, type: :controller do
  include Devise::Test::ControllerHelpers
  include AccountsHelpers

  let(:user) { create_user }

  controller do
    # Member action that never calls `authorize`.
    def show
      render plain: "executed"
    end

    # List action that never calls `policy_scope`.
    def index
      render plain: "executed"
    end
  end

  before do
    routes.draw do
      devise_for :users
      resources :anonymous, only: %i[index show]
    end
    sign_in user
  end

  it "fails a member action that performs no authorization with Pundit's 'authorization not performed' error" do
    expect { get :show, params: { id: 1 } }
      .to raise_error(Pundit::AuthorizationNotPerformedError)
  end

  it "fails a list action that applies no policy scope with Pundit's 'scoping not performed' error" do
    expect { get :index }
      .to raise_error(Pundit::PolicyScopingNotPerformedError)
  end

  context "when the member action authorizes explicitly" do
    controller do
      def show
        authorize User, policy_class: allowing_policy
        render plain: "executed"
      end

      private

      def allowing_policy
        Class.new(ApplicationPolicy) { def show? = true }
      end
    end

    it "is not blocked by the forced check (positive control)" do
      get :show, params: { id: 1 }

      expect(response).to have_http_status(:ok)
    end
  end

  context "when the list action applies the policy scope" do
    controller do
      def index
        policy_scope(User, policy_scope_class: ApplicationPolicy::Scope)
        render plain: "executed"
      end
    end

    it "is not blocked by the forced check (positive control)" do
      get :index

      expect(response).to have_http_status(:ok)
    end
  end
end

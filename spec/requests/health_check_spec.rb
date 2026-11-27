require "rails_helper"

RSpec.describe "Health check", type: :request do
  describe "GET /up" do
    it "responds with 200 when the application boots without exception" do
      get "/up"

      expect(response).to have_http_status(:ok)
    end
  end
end

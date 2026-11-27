require "rails_helper"
require "open3"

# Acceptance (ticket "Configurer Action Cable + squelette Vite/React"):
# the demonstration page of the React island exists in development and test
# only. Its path is left to the developer: the spec finds the GET route whose
# path contains "demo".
RSpec.describe "React island demonstration page", type: :request do
  include CableHelpers

  def demo_paths
    application_route_paths.grep(/demo/)
  end

  # Paths printed by `bin/rails routes` booted in production, in a clean
  # subprocess (no database needed: routes are loaded without connecting).
  def production_route_paths
    env = { "RAILS_ENV" => "production", "SECRET_KEY_BASE_DUMMY" => "1", "DATABASE_URL" => nil,
           "MAILER_SENDER" => "service@exemple.test", "MAILER_HOST" => "app.exemple.test" }
    output, status = Open3.capture2e(env, "bin/rails", "routes", chdir: Rails.root.to_s)
    expect(status).to be_success, output
    output
  end

  it "is routed in the test environment" do
    expect(demo_paths).not_to be_empty
  end

  it "is served with a 200 and an HTML document" do
    path = demo_paths.first.to_s
    expect(path).not_to be_empty

    get path

    expect(response).to have_http_status(:ok)
    expect(response.media_type).to eq("text/html")
  end

  it "is absent from the routes evaluated in production" do
    expect(production_route_paths.lines.grep(/demo/)).to be_empty
  end

  it "keeps the other routes in production (health check, Devise)" do
    output = production_route_paths

    expect(output).to match(%r{\s/up\b})
    expect(output).to match(%r{/users/sign_in})
  end
end

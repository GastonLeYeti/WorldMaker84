require "rails_helper"
require "open3"

# Lookbook does not mount itself: /lookbook must be routed explicitly, in
# development only. Routes are listed in a child process because the
# environment cannot be switched inside the running test process.
RSpec.describe "Lookbook mount" do
  def routes_in(environment)
    env = { "RAILS_ENV" => environment, "SECRET_KEY_BASE_DUMMY" => "1",
           "MAILER_SENDER" => "service@exemple.test", "MAILER_HOST" => "app.exemple.test" }
    output, status = Open3.capture2e(env, Rails.root.join("bin/rails").to_s, "routes", chdir: Rails.root.to_s)
    expect(status).to be_success, output
    output
  end

  it "routes /lookbook and the component previews in development" do
    expect(routes_in("development")).to match(%r{/lookbook})
  end

  it "routes no catalogue in production" do
    expect(routes_in("production")).not_to match(%r{/lookbook|/design-system})
  end

  it "routes no catalogue in test" do
    expect(routes_in("test")).not_to match(%r{/lookbook})
  end
end

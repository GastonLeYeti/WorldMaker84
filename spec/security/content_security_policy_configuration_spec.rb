require "rails_helper"
require "open3"

# Acceptance (ticket "Activer une Content Security Policy stricte à nonce"):
# the CSP configuration is loaded in a clean child process per environment.
# The Vite dev server origin (HTTP + hot reload WebSocket) appears in
# development only, never in production.
RSpec.describe "Content Security Policy configuration", :csp_configuration do
  SCRIPT = "policy = Rails.application.config.content_security_policy; puts 'CSP=' + (policy ? policy.build(nil) : '')".freeze

  # Header string built by the policy of the given environment.
  def policy_for(environment)
    env = { "RAILS_ENV" => environment, "SECRET_KEY_BASE_DUMMY" => "1", "DATABASE_URL" => nil,
            "MAILER_SENDER" => "service@exemple.test", "MAILER_HOST" => "app.exemple.test",
            "VITE_RUBY_PORT" => "3036" }
    output, status = Open3.capture2e(env, "bin/rails", "runner", SCRIPT, chdir: File.expand_path("../..", __dir__))
    expect(status).to be_success, output
    output.lines.grep(/^CSP=/).last.to_s.delete_prefix("CSP=").strip
  end

  let(:vite_origin) { %r{localhost:3036|127\.0\.0\.1:3036} }

  it "allows the Vite dev server origin and its WebSocket in development" do
    policy = policy_for("development")

    expect(policy).to be_present
    expect(policy).to match(vite_origin)
    expect(policy).to match(%r{ws://(localhost|127\.0\.0\.1):3036})
  end

  it "never mentions the Vite dev server origin or a WebSocket in production" do
    policy = policy_for("production")

    expect(policy).to be_present
    expect(policy).not_to match(%r{localhost|127\.0\.0\.1|:3036|\bwss?:})
  end

  it "keeps the strict directives in production, without unsafe-inline or unsafe-eval" do
    policy = policy_for("production")

    expect(policy).to include("default-src 'self'", "object-src 'none'", "frame-ancestors 'none'", "base-uri 'self'")
    expect(policy).not_to include("unsafe-inline")
    expect(policy).not_to include("unsafe-eval")
  end
end

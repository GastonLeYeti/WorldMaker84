require "spec_helper"
require "json"
require_relative "../support/dev_environment/sandbox_worktree"

# Local play mode (bin/play): the production configuration served in plain
# HTTP on the home network. Loaded in a child process, as the production
# hardening specs do, with a dummy secret key.
RSpec.describe "local play configuration", :production_hardening do
  PLAY_HOSTS = "salon-mac.local,192.168.1.20".freeze

  # Ruby run in production printing the transport and security settings.
  PLAY_SCRIPT = <<~'RUBY'.freeze
    require "json"
    require "rack/mock"
    app = Rails.application
    request = ->(url) { Rack::MockRequest.new(app).get(url) }
    allowed = request.call("http://salon-mac.local/up")
    by_address = request.call("http://192.168.1.20/up")
    foreign = request.call("http://evil.example/users/sign_in")
    loopback = request.call("http://localhost/users/sign_in")
    origins = Array(app.config.action_cable.allowed_request_origins)
    cable_allows = ->(origin) { origins.any? { |pattern| pattern === origin } }
    puts({
      "force_ssl" => app.config.force_ssl,
      "allowed_status" => allowed.status, "allowed_location" => allowed.headers["location"],
      "address_status" => by_address.status,
      "foreign_status" => foreign.status, "loopback_status" => loopback.status,
      "hsts" => allowed.headers["strict-transport-security"],
      "csp" => allowed.headers["content-security-policy"],
      "forgery_protection" => ActionController::Base.allow_forgery_protection,
      "session_secure" => app.config.session_options[:secure],
      "cable_play" => cable_allows.call("http://salon-mac.local:8484"),
      "cable_foreign" => cable_allows.call("http://evil.example:8484"),
      "url_options" => app.config.action_mailer.default_url_options,
      "deliveries" => app.config.action_mailer.perform_deliveries,
      "database" => ActiveRecord::Base.configurations.configs_for(env_name: "production").to_h { |config| [ config.name, config.database ] }
    }.to_json)
  RUBY

  def boot(env)
    base = { "SECRET_KEY_BASE_DUMMY" => "1", "MAILER_SENDER" => "service@exemple.test", "MAILER_HOST" => "salon-mac.local" }
    DevEnvironment.rails_runner(DevEnvironment::REPO_ROOT, PLAY_SCRIPT, rails_env: "production", env: base.merge(env), timeout: 180)
  end

  context "with WM84_LOCAL_PLAY=1 and the hosts of the home network" do
    let(:settings) do
      result = boot("WM84_LOCAL_PLAY" => "1", "WM84_PLAY_HOSTS" => PLAY_HOSTS, "WM84_PLAY_DATABASE" => nil)
      expect(result).to be_success, result.describe
      JSON.parse(result.last_line)
    end

    it "serves plain HTTP: no SSL redirect, no HSTS, no Secure session cookie" do
      expect(settings["force_ssl"]).to be(false)
      expect(settings.values_at("allowed_status", "address_status")).to eq([ 200, 200 ])
      expect(settings["allowed_location"]).to be_nil
      expect(settings["hsts"]).to be_nil
      expect(settings["session_secure"]).not_to be(true)
    end

    it "refuses any other host, localhost included" do
      expect(settings.values_at("foreign_status", "loopback_status")).to eq([ 403, 403 ])
    end

    it "keeps CSRF protection and the Content Security Policy" do
      expect(settings["forgery_protection"]).to be(true)
      expect(settings["csp"]).to include("default-src 'self'")
    end

    it "accepts Action Cable from the home network hosts only" do
      expect(settings["cable_play"]).to be(true)
      expect(settings["cable_foreign"]).to be(false)
    end

    it "builds e-mail links in http and sends no e-mail" do
      expect(settings["url_options"]).to include("protocol" => "http", "host" => "salon-mac.local")
      expect(settings["deliveries"]).to be(false)
    end

    it "uses the dedicated wm84_play databases" do
      expect(settings["database"]).to eq("primary" => "wm84_play", "cache" => "wm84_play_cache", "queue" => "wm84_play_queue", "cable" => "wm84_play_cable")
    end
  end

  it "refuses to start when WM84_PLAY_HOSTS holds a public host" do
    result = boot("WM84_LOCAL_PLAY" => "1", "WM84_PLAY_HOSTS" => "salon-mac.local,example.com")

    expect(result).to be_failed, result.describe
    expect(result.output).to include("WM84_PLAY_HOSTS")
  end

  it "leaves the hosting configuration unchanged without WM84_LOCAL_PLAY" do
    result = boot("WM84_LOCAL_PLAY" => nil, "WM84_PLAY_HOSTS" => PLAY_HOSTS)
    expect(result).to be_success, result.describe
    settings = JSON.parse(result.last_line)

    expect(settings["force_ssl"]).to be(true)
    expect(settings["foreign_status"]).to be_between(301, 308)
    expect(settings["url_options"]).to include("protocol" => "https")
    expect(settings["database"]["primary"]).to eq("world_maker84_production")
  end
end

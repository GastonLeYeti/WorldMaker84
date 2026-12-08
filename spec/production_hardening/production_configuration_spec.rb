require "spec_helper"
require "json"
require_relative "../support/dev_environment/sandbox_worktree"

# Trello: "Durcissement de production : MAILER_SENDER obligatoire, HTTPS forcé,
# hôte des liens d'e-mail configuré". The production configuration is loaded in
# a dedicated child process (RAILS_ENV=production, dummy secret key, controlled
# variables, no real secret). The name of the e-mail link host variable is left
# to the developer: the spec discovers it from the start-up failure message,
# which must name it (a variable whose name contains HOST or DOMAIN).
RSpec.describe "production hardening", :production_hardening do
  SENDER = "service@exemple.test".freeze
  LINK_HOST = "app.exemple.test".freeze
  HOST_VARIABLE_PATTERN = /\b([A-Z][A-Z0-9_]*(?:HOST|DOMAIN)[A-Z0-9_]*)\b/

  # Ruby run in production printing the values the criteria are about.
  CONFIGURATION_SCRIPT = <<~RUBY.freeze
    require "json"
    options = Rails.application.config.action_mailer.default_url_options
    puts({ "url_options" => options, "sender" => Devise.mailer_sender, "force_ssl" => Rails.application.config.force_ssl }.to_json)
  RUBY

  # Ruby run in production: HTTP redirect, HSTS on HTTPS, secure cookies.
  TRANSPORT_SCRIPT = <<~RUBY.freeze
    require "json"
    require "rack/mock"
    app = Rails.application
    http = Rack::MockRequest.new(app).get("http://#{LINK_HOST}/users/sign_in")
    https = Rack::MockRequest.new(app).get("https://#{LINK_HOST}/qa-missing-page")
    cookie_app = ->(_env) { [ 200, { "set-cookie" => [ "_session=1; path=/; httponly", "remember_user_token=2; path=/; httponly" ] }, [ "ok" ] ] }
    ssl = ActionDispatch::SSL.new(cookie_app, **Rails.application.config.ssl_options)
    cookies = Rack::MockRequest.new(ssl).get("https://#{LINK_HOST}/").headers["set-cookie"]
    puts({
      "http_status" => http.status, "http_location" => http.headers["location"],
      "hsts" => https.headers["strict-transport-security"],
      "cookies" => Array(cookies).flat_map { |cookie| cookie.to_s.split("\\n") },
      "session_httponly" => Rails.application.config.session_options[:httponly],
      "remember_options" => Devise.rememberable_options
    }.to_json)
  RUBY

  def repo = DevEnvironment::REPO_ROOT

  # Runs +ruby+ with bin/rails runner in +rails_env+ with +env+ added (nil unsets).
  def boot(ruby, env, rails_env: "production")
    base = { "SECRET_KEY_BASE_DUMMY" => "1", "MAILER_SENDER" => nil }
    DevEnvironment.rails_runner(repo, ruby, rails_env: rails_env, env: base.merge(env), timeout: 180)
  end

  # Name of the host variable, read from the failure of a production boot
  # that has a valid sender and no host variable.
  def host_variable
    @host_variable ||= begin
      result = boot(CONFIGURATION_SCRIPT, { "MAILER_SENDER" => SENDER })
      result.failed? ? result.output[HOST_VARIABLE_PATTERN, 1] : nil
    end
  end

  def valid_env
    raise "no production start-up failure names a host variable (HOST or DOMAIN)" unless host_variable

    { "MAILER_SENDER" => SENDER, host_variable => LINK_HOST }
  end

  # The start-up failure names the variable and the process ends on its own.
  def expect_boot_failure_naming(variable, env)
    result = boot(CONFIGURATION_SCRIPT, env)

    expect(result).to be_failed, "expected the start-up to fail: #{result.describe}"
    expect(result.output).to include(variable), "the message must name #{variable}: #{result.describe}"
  end

  describe "MAILER_SENDER in production" do
    [ [ "absent", nil ], [ "empty", "" ], [ "made of spaces", "   " ] ].each do |label, value|
      it "fails the start-up naming MAILER_SENDER when it is #{label}" do
        expect(host_variable).not_to be_nil, "no start-up failure names a host variable"

        expect_boot_failure_naming("MAILER_SENDER", { "MAILER_SENDER" => value, host_variable => LINK_HOST })
      end
    end

    it "uses the configured value, never the example.com fallback, when it is valid" do
      expect(host_variable).not_to be_nil
      result = boot(CONFIGURATION_SCRIPT, valid_env)

      expect(result).to be_success, result.describe
      expect(JSON.parse(result.last_line)["sender"]).to eq(SENDER)
    end
  end

  describe "e-mail link host in production" do
    it "fails the start-up with a message naming the host variable when it is absent" do
      result = boot(CONFIGURATION_SCRIPT, { "MAILER_SENDER" => SENDER })

      expect(result).to be_failed, result.describe
      expect(result.output).to match(HOST_VARIABLE_PATTERN), "the message must name the host variable: #{result.describe}"
    end

    [ [ "empty", "" ], [ "made of spaces", "   " ] ].each do |label, value|
      it "fails the start-up naming the host variable when it is #{label}" do
        expect(host_variable).not_to be_nil, "no start-up failure names a host variable"

        expect_boot_failure_naming(host_variable, { "MAILER_SENDER" => SENDER, host_variable => value })
      end
    end

    it "carries the configured host in https and never example.com when the value is valid" do
      expect(host_variable).not_to be_nil
      result = boot(CONFIGURATION_SCRIPT, valid_env)

      expect(result).to be_success, result.describe
      options = JSON.parse(result.last_line)["url_options"]
      expect(options["host"]).to eq(LINK_HOST)
      expect(options["protocol"]).to eq("https")
      expect(result.last_line).not_to include("example.com")
    end
  end

  describe "HTTPS in production (valid variables)" do
    let(:transport) do
      expect(host_variable).not_to be_nil
      result = boot(TRANSPORT_SCRIPT, valid_env)
      expect(result).to be_success, result.describe
      JSON.parse(result.last_line)
    end

    it "forces SSL" do
      result = boot(CONFIGURATION_SCRIPT, valid_env)

      expect(JSON.parse(result.last_line)["force_ssl"]).to be(true)
    end

    it "redirects a plain HTTP request to the same address in HTTPS" do
      expect(transport["http_status"]).to be_between(301, 308)
      expect(transport["http_location"]).to eq("https://#{LINK_HOST}/users/sign_in")
    end

    it "sends Strict-Transport-Security on an HTTPS response" do
      expect(transport["hsts"]).to match(/max-age=\d+/)
    end

    it "marks the session cookie and the remember-me cookie Secure" do
      expect(transport["cookies"].size).to eq(2)
      expect(transport["cookies"]).to all(match(/;\s*secure/i))
    end

    it "keeps the session and remember-me cookies HttpOnly" do
      expect(transport["cookies"]).to all(match(/;\s*httponly/i))
      expect(transport["session_httponly"]).not_to be(false)
      expect(transport["remember_options"]["httponly"]).not_to be(false)
    end
  end

  describe "development and test without MAILER_SENDER nor host variable" do
    %w[development test].each do |rails_env|
      it "boots in #{rails_env} with the fallback values" do
        result = boot(CONFIGURATION_SCRIPT, {}, rails_env: rails_env)

        expect(result).to be_success, result.describe
        expect(JSON.parse(result.last_line)["sender"].to_s).not_to be_empty
      end
    end
  end

  describe ".env.example" do
    let(:lines) { File.readlines(File.join(repo, ".env.example")) }

    # Comment block immediately above the assignment of +variable+.
    def comment_above(variable)
      index = lines.index { |line| line.start_with?("#{variable}=") }
      return nil unless index

      lines[0...index].reverse.take_while { |line| line.start_with?("#") }.reverse.join
    end

    it "lists the host variable without an example value" do
      expect(host_variable).not_to be_nil
      assignment = lines.find { |line| line.start_with?("#{host_variable}=") }

      expect(assignment).not_to be_nil, "#{host_variable} is missing from .env.example"
      expect(assignment.strip).to eq("#{host_variable}=")
    end

    %w[MAILER_SENDER HOST_VARIABLE].each do |name|
      it "says #{name == 'HOST_VARIABLE' ? 'the host variable' : name} is mandatory in production" do
        variable = name == "HOST_VARIABLE" ? host_variable : name
        comment = comment_above(variable.to_s).to_s

        expect(comment).to match(/(required|mandatory|obligatoire)[^\n]*production|production[^\n]*(required|mandatory|obligatoire)/i)
      end

      it "keeps #{name == 'HOST_VARIABLE' ? 'the host variable' : name} without the [required] marker (nothing is required in development)" do
        variable = name == "HOST_VARIABLE" ? host_variable : name

        expect(comment_above(variable.to_s).to_s).not_to include("[required]")
      end
    end

    it "no longer advertises a neutral example.com placeholder as the value when empty" do
      expect(comment_above("MAILER_SENDER").to_s).not_to match(/Empty:[^\n]*example\.com/)
    end
  end

  describe "documentation of the variables" do
    it "describes MAILER_SENDER and the host variable in docs/environnement-dev.md or docs/securite.md" do
      expect(host_variable).not_to be_nil
      documents = %w[docs/environnement-dev.md docs/securite.md].map { |path| File.read(File.join(repo, path)) }.join

      expect(documents).to include("MAILER_SENDER")
      expect(documents).to include(host_variable)
    end
  end
end

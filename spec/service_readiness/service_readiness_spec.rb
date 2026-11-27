require "rails_helper"
require "json"
require_relative "../support/dev_environment/sandbox_worktree"

# Service-readiness guard (Trello XBh17lKV): the prerequisites already delivered
# for going into service must not regress silently. This group runs inside the
# RSpec step of bin/ci and of the GitHub CI (`bundle exec rspec`), and alone with
# `bundle exec rspec spec/service_readiness`. Every failure message starts with
# the guarantee that is violated. The documented list is in
# docs/environnement-dev.md, section "Prérequis de mise en service contrôlés en CI".
#
# The detailed behaviour of each guarantee stays specified in the existing specs
# (spec/production_hardening/, spec/devise_setup/, spec/requests/users/,
# spec/routing/); this group only asserts the guarantee itself, minimally, so
# that it is read in one place.
RSpec.describe "service readiness prerequisites", :service_readiness, type: :request do
  include AccountsHelpers
  include ResetMailHelpers

  SERVICE_SENDER = "service@exemple.test".freeze
  SERVICE_HOST = "app.exemple.test".freeze

  # Prints, as JSON, what the production configuration says about the mailer and TLS.
  PRODUCTION_SCRIPT = <<~RUBY.freeze
    require "json"
    puts({
      "force_ssl" => Rails.application.config.force_ssl,
      "url_options" => Rails.application.config.action_mailer.default_url_options,
      "sender" => Devise.mailer_sender
    }.to_json)
  RUBY

  # Boots the production configuration in a child process with +env+ added
  # (nil unsets a variable); no real secret is involved.
  def boot_production(env)
    base = { "SECRET_KEY_BASE_DUMMY" => "1", "MAILER_SENDER" => nil, "MAILER_HOST" => nil }
    DevEnvironment.rails_runner(DevEnvironment::REPO_ROOT, PRODUCTION_SCRIPT, rails_env: "production",
                                                                             env: base.merge(env), timeout: 180)
  end

  # Observable answer of "forgot password" for +email+, redirect followed.
  def forgot_password_answer(email)
    reset!
    post "/users/password", params: { user: { email: email } }
    observable_response_after_redirect("player@example.com", "nobody@example.com")
  end

  describe "guarantee 1: Devise paranoid mode (réponse identique pour une adresse inconnue)" do
    let(:guarantee) { "Garantie « réponse identique pour une adresse inconnue » (Devise config.paranoid = true)" }

    before do
      ActionMailer::Base.deliveries.clear
      create_user(email: "player@example.com")
    end

    it "answers an unknown address exactly as a registered one" do
      known = forgot_password_answer("player@example.com")
      unknown = forgot_password_answer("nobody@example.com")

      expect(unknown).to eq(known), "#{guarantee} violated: the answer differs between a known and an unknown address"
    end

    it "sends no e-mail to an unknown address" do
      ActionMailer::Base.deliveries.clear
      forgot_password_answer("nobody@example.com")

      expect(ActionMailer::Base.deliveries).to be_empty, "#{guarantee} violated: an e-mail left for an unknown address"
    end

    it "keeps config.paranoid enabled" do
      expect(Devise.paranoid).to be(true), "#{guarantee} violated: Devise.paranoid is not true"
    end
  end

  describe "guarantee 2: MAILER_SENDER is mandatory in production" do
    {
      "absent" => nil, "empty" => "", "made of spaces" => "   "
    }.each do |label, value|
      it "refuses to start in production when MAILER_SENDER is #{label}" do
        result = boot_production("MAILER_SENDER" => value, "MAILER_HOST" => SERVICE_HOST)

        expect(result).to be_failed,
                          "Garantie MAILER_SENDER violated: production starts with MAILER_SENDER #{label} " \
                          "(sender: #{result.last_line})"
        expect(result.output).to include("MAILER_SENDER"),
                                 "Garantie MAILER_SENDER: the start-up failure must name the variable"
      end
    end

    it "never falls back to an example.com sender in production" do
      result = boot_production("MAILER_SENDER" => SERVICE_SENDER, "MAILER_HOST" => SERVICE_HOST)

      expect(result).to be_success, "Garantie MAILER_SENDER: production does not start: #{result.describe}"
      expect(JSON.parse(result.last_line)["sender"]).to eq(SERVICE_SENDER),
                                                        "Garantie MAILER_SENDER violated: fallback sender used in production"
    end
  end

  describe "guarantee 3: force_ssl and https links in production" do
    let(:configuration) do
      result = boot_production("MAILER_SENDER" => SERVICE_SENDER, "MAILER_HOST" => SERVICE_HOST)
      expect(result).to be_success, "Garantie force_ssl / https: production does not start: #{result.describe}"
      JSON.parse(result.last_line)
    end

    it "forces SSL" do
      expect(configuration["force_ssl"]).to be(true), "Garantie force_ssl violated: force_ssl is not true in production"
    end

    it "builds the e-mail links in https on the configured host" do
      options = configuration["url_options"]

      expect(options["protocol"]).to eq("https"), "Garantie https violated: e-mail links use #{options['protocol'].inspect}"
      expect(options["host"]).to eq(SERVICE_HOST), "Garantie https violated: e-mail links host is #{options['host'].inspect}"
    end
  end

  describe "guarantee 4: no default Devise account deletion route" do
    %w[destroy cancel].each do |action|
      it "routes nothing to devise/registrations##{action}" do
        offending = Rails.application.routes.routes.select do |route|
          route.defaults[:controller] == "devise/registrations" && route.defaults[:action] == action
        end

        expect(offending.map { |route| "#{route.verb} #{route.path.spec}" }).to be_empty,
                                                                                "Garantie registrations##{action} violated: " \
                                                                                "a route leads to devise/registrations##{action} (DELETE /users)"
      end
    end
  end
end

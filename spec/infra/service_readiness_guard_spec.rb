require "spec_helper"
require_relative "../support/dev_environment/sandbox_worktree"

# Acceptance (Trello XBh17lKV "[Mise en service] Contrôle automatisé en CI des
# prérequis de mise en service").
#
# Contract asked of the developer:
# - the dedicated group lives in `spec/service_readiness/` (the path the ticket
#   gives as example) and runs, alone, with
#   `bundle exec rspec spec/service_readiness` in the test environment; it may
#   reuse or reference the existing specs, as long as that command checks the
#   four guarantees;
# - the failure output of the group names the violated guarantee, with these
#   words: « réponse identique pour une adresse inconnue » (paranoid mode),
#   `MAILER_SENDER`, `force_ssl`, `https`, `registrations#destroy`,
#   `registrations#cancel`.
#
# Method: a disposable copy of the working tree (DevEnvironment::SandboxWorktree)
# where one guarantee at a time is broken by a small textual change of the
# configuration, then the group is run there as the RSpec step of `bin/ci`
# would run it. The mutations rely on the current shape of the configuration:
# if it is refactored, the example says which pattern is missing and the
# mutation must be adapted, never removed.
RSpec.describe "service readiness guard in CI", :dev_environment do
  # Folder of the dedicated group.
  def group_path = "spec/service_readiness"

  def repo = DevEnvironment::REPO_ROOT

  before(:all) do
    @sandbox = DevEnvironment::SandboxWorktree.create("ready")
    node_modules = File.join(DevEnvironment::REPO_ROOT, "node_modules")
    File.symlink(node_modules, File.join(@sandbox.path, "node_modules")) if File.directory?(node_modules)
    @prepared = @sandbox.isolated? &&
                @sandbox.run("bin/rails", "db:prepare", env: { "RAILS_ENV" => "test" }, timeout: 300).success?
  end

  after(:all) { @sandbox&.destroy }

  # Runs the dedicated group inside the sandbox, as the RSpec step of bin/ci.
  def run_group
    expect(@prepared).to be(true), "the sandbox test database could not be prepared"
    expect(File.directory?(File.join(@sandbox.path, group_path))).to be(true), "#{group_path}/ does not exist"

    @sandbox.run("bundle", "exec", "rspec", group_path, "--no-color", env: { "RAILS_ENV" => "test" }, timeout: 900)
  end

  # Applies +change+ (a lambda on the file content) to +relative+ inside the
  # sandbox, runs the group, then restores the file.
  def run_group_with(relative, pattern, &change)
    file = File.join(@sandbox.path, relative)
    original = File.read(file)
    expect(original).to match(pattern), "#{relative} no longer matches #{pattern.inspect}: adapt the mutation"

    File.write(file, change.call(original))
    run_group
  ensure
    File.write(file, original) if original
  end

  # The group failed and its report names the guarantee.
  def expect_failure_naming(result, guarantee)
    expect(result).to be_failed, "the group must fail when the guarantee breaks: #{result.describe}"
    expect(result.output).to match(/[1-9]\d* failures?/), result.describe
    expect(result.output).to include(guarantee), "the failure must name « #{guarantee} »: #{result.describe}"
  end

  # Inserts +lines+ right after `devise_scope :user do` in config/routes.rb.
  def add_registration_route(source, line)
    source.sub(/(devise_scope :user do\n)/) { "#{Regexp.last_match(1)}    #{line}\n" }
  end

  it "passes, with at least one example, on the configuration as delivered" do
    result = run_group

    expect(result).to be_success, result.describe
    expect(result.output).to match(/[1-9]\d* examples?, 0 failures/), result.describe
  end

  describe "criterion 1: given the group and a working copy where `config.paranoid` is switched to false, " \
           "when bin/ci runs, then the RSpec step fails with a message naming the guarantee « réponse " \
           "identique pour une adresse inconnue »; back to true, the group passes" do
    it "fails naming « réponse identique pour une adresse inconnue » when paranoid is false" do
      result = run_group_with("config/initializers/devise.rb", /^\s*config\.paranoid = true$/) do |source|
        source.sub(/^(\s*)config\.paranoid = true$/) { "#{Regexp.last_match(1)}config.paranoid = false" }
      end

      expect_failure_naming(result, "réponse identique pour une adresse inconnue")
    end
  end

  describe "criterion 2: given a production start-up with MAILER_SENDER absent, then empty, when the group " \
           "runs it, then each start-up fails naming MAILER_SENDER, and a change reintroducing a fallback " \
           "value (no-reply@example.com) makes the group fail" do
    it "fails naming MAILER_SENDER when production falls back to no-reply@example.com" do
      pattern = /^(\s*)config\.mailer_sender = .*?\n\n/m
      result = run_group_with("config/initializers/devise.rb", pattern) do |source|
        source.sub(pattern) do
          "#{Regexp.last_match(1)}config.mailer_sender = ENV[\"MAILER_SENDER\"].to_s.strip.presence || " \
            "\"no-reply@example.com\"\n\n"
        end
      end

      expect_failure_naming(result, "MAILER_SENDER")
    end
  end

  describe "criterion 3: given the production configuration, when the group inspects it, then force_ssl is " \
           "true and the mailer default_url_options carry https and the configured host; switching force_ssl " \
           "to false or the protocol to http makes the group fail naming the guarantee" do
    it "fails naming force_ssl when force_ssl is false in production" do
      result = run_group_with("config/environments/production.rb", /^\s*config\.force_ssl = true$/) do |source|
        source.sub(/^(\s*)config\.force_ssl = true$/) { "#{Regexp.last_match(1)}config.force_ssl = false" }
      end

      expect_failure_naming(result, "force_ssl")
    end

    it "fails naming https when the e-mail links switch to http in production" do
      result = run_group_with("config/environments/production.rb", /protocol: "https"/) do |source|
        source.sub('protocol: "https"', 'protocol: "http"')
      end

      expect_failure_naming(result, "https")
    end
  end

  describe "criterion 4: given the application routes, when the group walks them, then none leads to " \
           "devise/registrations#destroy nor #cancel; reintroducing one makes the group fail; and the " \
           "documentation lists the 4 guarantees with the path of the group" do
    it "fails naming registrations#destroy when DELETE /users is routed again" do
      result = run_group_with("config/routes.rb", /devise_scope :user do\n/) do |source|
        add_registration_route(source, 'delete "users", to: "devise/registrations#destroy"')
      end

      expect_failure_naming(result, "registrations#destroy")
    end

    it "fails naming registrations#cancel when GET /users/cancel is routed again" do
      result = run_group_with("config/routes.rb", /devise_scope :user do\n/) do |source|
        add_registration_route(source, 'get "users/cancel", to: "devise/registrations#cancel"')
      end

      expect_failure_naming(result, "registrations#cancel")
    end

    it "lists the 4 guarantees with the path of the group in docs/environnement-dev.md or docs/securite.md" do
      sections = %w[docs/environnement-dev.md docs/securite.md].filter_map do |path|
        text = File.read(File.join(repo, path))
        text.split(/^(?=#+ )/).find { |section| section.include?(group_path) }
      end

      expect(sections).not_to be_empty, "no section of the documentation names #{group_path}"
      section = sections.join
      expect(section).to match(/parano/i)
      expect(section).to include("MAILER_SENDER")
      expect(section).to include("force_ssl")
      expect(section).to include("https")
      expect(section).to match(%r{registrations#destroy|DELETE /users})
    end
  end

  describe "the group runs in the RSpec step of bin/ci and of the GitHub CI" do
    it "is not excluded from `bundle exec rspec` (no path restriction, no exclusion pattern)" do
      ci = File.read(File.join(repo, "config/ci.rb"))
      workflow = File.read(File.join(repo, ".github/workflows/ci.yml"))
      options = %w[.rspec spec/spec_helper.rb spec/rails_helper.rb].map { |path| File.read(File.join(repo, path)) }.join

      expect(ci).to include('"bundle exec rspec"')
      expect(workflow).to match(/run: bundle exec rspec\s*$/)
      expect(options).not_to match(/exclude[-_]pattern.*service_readiness|filter_run_excluding.*service_readiness/)
    end
  end
end

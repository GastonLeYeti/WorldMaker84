require "spec_helper"
require "tmpdir"
require_relative "../support/dev_environment/sandbox_worktree"

# Client request (no Trello card): every Dependabot PR bumping uri broke
# bin/dev and bin/doctor ("You have already activated uri 1.1.1, but your
# Gemfile requires uri 1.1.2"). The scripts must set up the bundle before
# requiring anything that activates a gem.
RSpec.describe "Gem activation order in bin/dev and bin/doctor", :dev_environment do
  probe = File.expand_path("../support/dev_environment/gem_activation_probe.rb", __dir__)

  %w[bin/dev bin/doctor].each do |script|
    context "given `#{script}` run while Gemfile.lock may pin a default gem (uri, digest...) " \
            "at another version than the one shipped with Ruby" do
      it "then the bundle is set up before any gem is activated" do
        Dir.mktmpdir("wm84-gem-activation-probe") do |dir|
          output = File.join(dir, "activated")
          env = { "RUBYOPT" => "-r#{probe}", "GEM_ACTIVATION_PROBE_OUTPUT" => output }

          result = DevEnvironment.run(DevEnvironment::REPO_ROOT, script, env: env, timeout: 60)

          expect(File).to exist(output), "#{script} never set up the bundle: #{result.describe}"
          expect(File.read(output).split("\n")).to be_empty,
                                                   "gems activated before Bundler: #{File.read(output).inspect}"
        end
      end
    end
  end
end

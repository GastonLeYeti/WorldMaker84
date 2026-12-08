require "spec_helper"
require_relative "../support/dev_environment/sandbox_worktree"

# Trello: "[Prio 0] Mettre en place bin/dev avec isolation par worktree".
# Runs bin/doctor from the checkout under test, in the ambient environment
# (PostgreSQL reachable, no bin/dev running for this checkout).
RSpec.describe "bin/doctor", :dev_environment do
  # One OK line is expected for each of these checks.
  def checks
    {
      "Ruby version" => /ruby/i,
      "PostgreSQL" => /postgres/i,
      "ports" => /port/i,
      "environment variables" => /variable|env/i
    }
  end

  context "given a healthy environment, when `bin/doctor` is run" do
    it "then it prints one OK line per check (Ruby version, PostgreSQL, ports, environment variables) " \
       "and exits with code 0" do
      doctor = File.join(DevEnvironment::REPO_ROOT, "bin/doctor")
      expect(File.executable?(doctor)).to be(true), "bin/doctor is missing"

      result = DevEnvironment.run(DevEnvironment::REPO_ROOT, "bin/doctor", timeout: 60)

      expect(result).to be_success, result.describe
      ok_lines = result.output.lines.grep(/\bOK\b/)
      checks.each do |check, pattern|
        expect(ok_lines.grep(pattern)).not_to be_empty, "no OK line for #{check}: #{result.describe}"
      end
    end
  end
end

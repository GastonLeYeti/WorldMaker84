require "spec_helper"
require "socket"
require_relative "../support/dev_environment/sandbox_worktree"

# Trello: "[Prio 0] Mettre en place bin/dev avec isolation par worktree".
# PostgreSQL is made unreachable by pointing the standard Rails DATABASE_URL
# (and the libpq PGHOST/PGPORT variables) at a local port nobody listens on.
RSpec.describe "Startup scripts with PostgreSQL unreachable", :dev_environment do
  # A local TCP port that was free a moment ago: nothing answers on it.
  def closed_port
    server = TCPServer.new("127.0.0.1", 0)
    server.addr[1]
  ensure
    server&.close
  end

  # Runs +script+ from the checkout under test against an unreachable PostgreSQL.
  def run_with_unreachable_postgresql(script, port)
    env = {
      "DATABASE_URL" => "postgres://127.0.0.1:#{port}",
      "PGHOST" => "127.0.0.1",
      "PGPORT" => port.to_s
    }
    DevEnvironment.run(DevEnvironment::REPO_ROOT, script, env: env, timeout: 60)
  end

  # Expectations shared by bin/dev and bin/doctor.
  def expect_explicit_postgresql_failure(result, port)
    expect(result).to be_failed, "expected the script to stop on its own with a non-zero exit code: #{result.describe}"
    expect(result.output).to match(/postgres/i), "message must name PostgreSQL: #{result.describe}"
    expect(result.output).to include("127.0.0.1"), "message must name the host tried: #{result.describe}"
    expect(result.output).to include(port.to_s), "message must name the port tried: #{result.describe}"
    expect(result.output).not_to match(DevEnvironment::RUBY_BACKTRACE_FRAME),
      "no raw Ruby exception trace expected: #{result.describe}"
  end

  %w[bin/dev bin/doctor].each do |script|
    context "given PostgreSQL stopped or unreachable, when `#{script}` is run" do
      it "then it stops with a non-zero exit code and an explicit message naming PostgreSQL " \
         "and the host/port tried, without a raw Ruby exception trace" do
        expect(File.executable?(File.join(DevEnvironment::REPO_ROOT, script))).to be(true), "#{script} is missing"
        port = closed_port

        result = run_with_unreachable_postgresql(script, port)

        expect_explicit_postgresql_failure(result, port)
      end
    end
  end
end

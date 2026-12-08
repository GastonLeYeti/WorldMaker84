require "spec_helper"
require_relative "../support/dev_environment/sandbox_worktree"

# Trello: "Aligner le nom des bases de développement sur wm84_<env>_<worktree>
# et durcir bin/dev / bin/doctor (DATABASE_URL, PORT)".
# bin/dev and bin/doctor of the checkout under test are run with an invalid
# DATABASE_URL or PORT: each must stop on its own, with an explicit message,
# without a raw Ruby exception and without leaking any secret.
RSpec.describe "bin/dev and bin/doctor input validation", :dev_environment do
  scripts = %w[bin/doctor bin/dev]

  # Fake password used as a sentinel: it must never be printed.
  sentinel_password = "S3cr3tFactice"
  malformed_database_url = "postgres://u:#{sentinel_password}@127.0.0.1:1/x y"
  database_url_with_database_name = "postgres://localhost/somedb"

  # Matches the startup banner of a Puma server that started listening.
  server_listening = /Listening on|Puma starting|Use Ctrl-C to stop/

  # Runs +script+ from the checkout under test with +env+. A script that does
  # not stop on its own within +timeout+ seconds is killed (and reported as
  # timed out): a started server never outlives the example.
  def run_script(script, env, timeout: 60)
    expect(File.executable?(File.join(DevEnvironment::REPO_ROOT, script))).to be(true), "#{script} is missing"
    DevEnvironment.run(DevEnvironment::REPO_ROOT, script, env: env, timeout: timeout)
  end

  # The script ended on its own with a non-zero code, without a raw Ruby
  # exception (neither backtrace frame nor exception class name).
  def expect_clean_failure(result)
    expect(result).to be_failed, "expected the script to stop on its own with a non-zero exit code: #{result.describe}"
    expect(result.output).not_to match(DevEnvironment::RUBY_BACKTRACE_FRAME),
      "no raw Ruby exception trace expected: #{result.describe}"
    expect(result.output).not_to match(DevEnvironment::RUBY_EXCEPTION_CLASS),
      "no Ruby exception class expected in the output: #{result.describe}"
  end

  scripts.each do |script|
    context "given `DATABASE_URL=postgres://u:#{sentinel_password}@127.0.0.1:1/x y` (malformed URL, " \
            "fake password), when `#{script}` is run" do
      it "then it exits with a non-zero code, a message names DATABASE_URL as malformed, and the whole " \
         "output (stdout + stderr) contains neither the password nor the raw URL nor a Ruby exception trace" do
        result = run_script(script, { "DATABASE_URL" => malformed_database_url })

        expect_clean_failure(result)
        expect(result.output).to include("DATABASE_URL"), "message must name DATABASE_URL: #{result.describe}"
        expect(result.output).to match(/malformed|invalid|not a valid|cannot be parsed|mal form/i),
          "message must say DATABASE_URL is malformed: #{result.describe}"
        expect(result.output).not_to include(sentinel_password), "the password leaked: #{result.describe}"
        expect(result.output).not_to include("postgres://u:"), "the raw URL leaked: #{result.describe}"
        expect(result.output).not_to include("127.0.0.1:1/x y"), "the raw URL leaked: #{result.describe}"
      end
    end

    context "given `DATABASE_URL=#{database_url_with_database_name}` (URL carrying a database name), " \
            "when `#{script}` is run" do
      it "then it exits with a non-zero code before starting anything, with a message naming DATABASE_URL " \
         "and explaining that the database name is derived from the worktree and must not be in the URL; " \
         "no server listens on the worktree port" do
        result = run_script(script, { "DATABASE_URL" => database_url_with_database_name })

        expect_clean_failure(result)
        expect(result.output).not_to match(server_listening), "a server was started: #{result.describe}"
        expect(result.output).to include("DATABASE_URL"), "message must name DATABASE_URL: #{result.describe}"
        expect(result.output).to match(/worktree/i),
          "message must explain the database name is derived from the worktree: #{result.describe}"
        expect(result.output).to match(/database name|nom de (la )?base/i),
          "message must say the URL must not carry a database name: #{result.describe}"
      end
    end

    context "given `PORT=abc`, when `#{script}` is run" do
      it "then it exits with a non-zero code and a message naming PORT and saying a number is expected, " \
         "without a Ruby exception trace (ArgumentError)" do
        result = run_script(script, { "PORT" => "abc" })

        expect_clean_failure(result)
        expect(result.output).not_to include("ArgumentError"), result.describe
        expect(result.output).to include("PORT"), "message must name PORT: #{result.describe}"
        expect(result.output).to match(/number|numeric|integer|nombre|entier/i),
          "message must say a number is expected: #{result.describe}"
      end
    end
  end
end

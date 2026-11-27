require "spec_helper"
require "json"
require_relative "../support/dev_environment/sandbox_worktree"

# Trello: "[Prio 0] Mettre en place bin/dev avec isolation par worktree".
# A brand-new disposable worktree of this checkout (no .env, no database yet).
RSpec.describe "bin/setup idempotence", :dev_environment do
  before(:all) do
    @worktree = DevEnvironment::SandboxWorktree.create("charlie")
  end

  after(:all) do
    @worktree&.destroy
  end

  # Ruby printing, for the current database, its oid (changes if the database
  # is dropped and recreated), whether migrations are pending, and the row
  # count of every table (grows if setup duplicates data).
  def fingerprint_script
    <<~RUBY
    connection = ActiveRecord::Base.connection
    oid = connection.select_value("SELECT oid FROM pg_database WHERE datname = current_database()")
    pending = ActiveRecord::Base.connection_pool.migration_context.needs_migration?
    counts = connection.tables.sort.to_h { |table| [table, connection.select_value("SELECT COUNT(*) FROM \#{connection.quote_table_name(table)}")] }
    puts({ "oid" => oid, "pending" => pending, "counts" => counts }.to_json)
    RUBY
  end

  # Fingerprint of the +rails_env+ database of the sandbox, parsed from JSON.
  def fingerprint(rails_env)
    result = @worktree.rails_runner(fingerprint_script, rails_env: rails_env)
    expect(result).to be_success, "#{rails_env} database missing or unreachable: #{result.describe}"
    JSON.parse(result.last_line)
  end

  # Names of the PostgreSQL databases that belong to the sandbox.
  def sandbox_databases
    ruby = "puts ActiveRecord::Base.connection.select_values('SELECT datname FROM pg_database ORDER BY 1').to_json"
    result = @worktree.rails_runner(ruby, rails_env: "development")
    expect(result).to be_success, result.describe
    JSON.parse(result.last_line).select { |name| @worktree.identifies?(name) }
  end

  # Runs bin/setup once and expects it to finish on its own with exit code 0.
  def run_setup(attempt)
    result = @worktree.run("bin/setup", timeout: 600)
    expect(result).to be_success, "bin/setup run ##{attempt} must terminate with exit code 0: #{result.describe}"
  end

  context "given a brand-new worktree, when `bin/setup` is run twice in a row" do
    it "then both runs exit with code 0, the second recreates or duplicates nothing, " \
       "and the development and test databases of the worktree exist and are migrated" do
      expect(@worktree).to be_isolated,
        "databases #{@worktree.database_names.inspect} do not identify the worktree (token #{@worktree.token}); " \
        "refusing to run bin/setup against a shared database"

      run_setup(1)
      databases_after_first = sandbox_databases
      fingerprints_after_first = DevEnvironment::SandboxWorktree::RAILS_ENVS.to_h { |env| [ env, fingerprint(env) ] }

      run_setup(2)

      expect(sandbox_databases).to eq(databases_after_first)
      fingerprints_after_first.each do |rails_env, first|
        second = fingerprint(rails_env)
        expect(second["oid"]).to eq(first["oid"]), "#{rails_env} database was recreated by the second run"
        expect(second["counts"]).to eq(first["counts"]), "#{rails_env} data was duplicated by the second run"
        expect(second["pending"]).to be(false), "#{rails_env} database has pending migrations"
      end
    end
  end
end

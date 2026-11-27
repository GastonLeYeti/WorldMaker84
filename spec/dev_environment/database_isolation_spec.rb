require "spec_helper"
require "active_record/version"
require_relative "../support/dev_environment/sandbox_worktree"

# Trello: "[Prio 0] Mettre en place bin/dev avec isolation par worktree".
# Two disposable worktrees of this checkout, on two different branches, stand
# for two worktrees sharing the same local PostgreSQL instance. No database name
# format or source (branch or worktree) is imposed: only distinct names that
# carry a readable identifier of the worktree or of the branch.
RSpec.describe "Per-worktree database isolation", :dev_environment do
  before(:all) do
    @alpha = DevEnvironment::SandboxWorktree.create("alpha")
    @bravo = DevEnvironment::SandboxWorktree.create("bravo")
  end

  after(:all) do
    [ @alpha, @bravo ].compact.each(&:destroy)
  end

  # Table created by the probe migration.
  def probe_table
    "qa_isolation_probes"
  end

  # Writes into +worktree+ a migration creating the probe table.
  def add_probe_migration(worktree)
    migration_version = "#{ActiveRecord::VERSION::MAJOR}.#{ActiveRecord::VERSION::MINOR}"
    timestamp = Time.now.utc.strftime("%Y%m%d%H%M%S")
    file = File.join(worktree.path, "db/migrate/#{timestamp}_create_qa_isolation_probes.rb")
    FileUtils.mkdir_p(File.dirname(file))
    File.write(file, <<~RUBY)
      class CreateQaIsolationProbes < ActiveRecord::Migration[#{migration_version}]
        def change
          create_table :#{probe_table}
        end
      end
    RUBY
  end

  # Returns "true" or "false": does the probe table exist in the development
  # database of +worktree+?
  def probe_table_exists_in(worktree)
    result = worktree.rails_runner("puts ActiveRecord::Base.connection.table_exists?(#{probe_table.inspect})",
                                   rails_env: "development")
    expect(result).to be_success, result.describe
    result.last_line
  end

  # Output of bin/rails db:migrate:status in the development database of +worktree+.
  def migrate_status_of(worktree)
    result = worktree.run("bin/rails", "db:migrate:status", env: { "RAILS_ENV" => "development" })
    expect(result).to be_success, result.describe
    result.output
  end

  # Fails before any write when a sandbox would share a database with another
  # checkout: the missing isolation is the reason for the failure.
  def expect_isolated(*worktrees)
    worktrees.each do |worktree|
      expect(worktree).to be_isolated,
        "databases #{worktree.database_names.inspect} of worktree #{worktree.path} (branch #{worktree.branch}) " \
        "do not identify it (token #{worktree.token}); refusing to write to a shared database"
    end
  end

  context "given two worktrees on two different branches, when `bin/rails runner \"puts " \
          "ActiveRecord::Base.connection_db_config.database\"` runs in each (development, then RAILS_ENV=test)" do
    it "then the four database names displayed are all different" do
      names = [ @alpha, @bravo ].flat_map { |worktree| worktree.database_names.values }

      expect(names.uniq.size).to eq(4), "expected 4 distinct database names, got #{names.inspect}"
    end

    it "then each database name contains a readable identifier of its worktree or branch" do
      [ @alpha, @bravo ].each do |worktree|
        worktree.database_names.each do |rails_env, name|
          expect(worktree.identifies?(name)).to be(true),
            "#{rails_env} database #{name.inspect} does not identify worktree #{File.basename(worktree.path)} " \
            "nor branch #{worktree.branch}"
        end
      end
    end
  end

  context "given two initialised worktrees A and B, when a test migration is applied in A (`bin/rails db:migrate`)" do
    it "then `bin/rails db:migrate:status` in B is unchanged and the created table does not exist in B's database" do
      expect_isolated(@alpha, @bravo)
      [ @alpha, @bravo ].each do |worktree|
        prepared = worktree.run("bin/rails", "db:prepare", env: { "RAILS_ENV" => "development" }, timeout: 300)
        expect(prepared).to be_success, prepared.describe
      end
      status_of_b_before = migrate_status_of(@bravo)

      add_probe_migration(@alpha)
      migrated = @alpha.run("bin/rails", "db:migrate", env: { "RAILS_ENV" => "development" }, timeout: 300)

      expect(migrated).to be_success, migrated.describe
      expect(probe_table_exists_in(@alpha)).to eq("true")
      expect(migrate_status_of(@bravo)).to eq(status_of_b_before)
      expect(probe_table_exists_in(@bravo)).to eq("false")
    end
  end
end

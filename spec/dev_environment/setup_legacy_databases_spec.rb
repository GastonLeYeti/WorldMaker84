require "spec_helper"
require_relative "../support/dev_environment/sandbox_worktree"

# Trello: "Aligner le nom des bases de développement sur wm84_<env>_<worktree>
# et durcir bin/dev / bin/doctor (DATABASE_URL, PORT)".
# A worktree that already owns its databases under the former format
# world_maker84_<env>_<slug> runs bin/setup: the new databases are created and
# migrated, and no database is ever dropped automatically.
#
# The segment <worktree> of the new names is not pinned: whether it keeps the
# dashes of the directory name or turns them into underscores is still being
# settled with the client. Only the prefix wm84_, the <env> segment and the
# presence of the worktree identifier (normalised) are checked.
RSpec.describe "bin/setup with former world_maker84_* databases", :dev_environment do
  before(:all) do
    @worktree = DevEnvironment::SandboxWorktree.create("foxtrot")
  end

  after(:all) do
    next unless @worktree

    @worktree.drop_databases_named(*legacy_databases) if @worktree.isolated?
    @worktree.destroy
  end

  # Slug of the worktree under the former naming (lowercase, other characters
  # turned into underscores), as produced before the ticket.
  def legacy_slug
    @worktree.directory_name.downcase.gsub(/[^a-z0-9]+/, "_")
  end

  # Former databases the worktree already owns.
  def legacy_databases
    [ "world_maker84_development_#{legacy_slug}", "world_maker84_test_#{legacy_slug}" ]
  end

  # Ruby printing, as JSON, for every configuration of the current
  # environment: its database, whether the schema is loaded and whether
  # migrations are pending.
  def migration_state_script
    <<~RUBY
      require "json"
      states = ActiveRecord::Base.configurations.configs_for(env_name: Rails.env).to_h do |config|
        ActiveRecord::Base.establish_connection(config)
        connection = ActiveRecord::Base.connection
        [ config.name, { "database" => config.database,
                         "loaded" => connection.table_exists?("schema_migrations"),
                         "pending" => ActiveRecord::Base.connection_pool.migration_context.needs_migration? } ]
      end
      puts states.to_json
    RUBY
  end

  # Migration state of every database of +rails_env+ in the sandbox.
  def migration_state(rails_env)
    result = @worktree.rails_runner(migration_state_script, rails_env: rails_env)
    expect(result).to be_success, "#{rails_env} databases missing or unreachable: #{result.describe}"
    JSON.parse(result.last_line)
  end

  # Runs bin/setup once; returns the CommandResult.
  def run_setup
    @worktree.run("bin/setup", env: { "WORKTREE_SLUG" => "", "DATABASE_NAME_FORMAT" => "", "DATABASE_URL" => nil },
                               timeout: 600)
  end

  # True when +name+ is a new-format database of +short_env+ for the sandbox.
  def new_format_database?(name, short_env)
    name.start_with?("wm84_#{short_env}_") && @worktree.identifies?(name.delete_prefix("wm84_#{short_env}_"))
  end

  context "given a worktree already owning world_maker84_development_<slug> and world_maker84_test_<slug>, " \
          "when `bin/setup` is run twice in a row" do
    before(:all) do
      expect(@worktree).to be_isolated,
        "databases #{@worktree.database_names.inspect} do not identify the worktree (token #{@worktree.token}); " \
        "refusing to run bin/setup against a shared database"
      @worktree.create_databases(*legacy_databases)
      @databases_before = @worktree.server_databases
      @setup_runs = [ run_setup, run_setup ]
      @databases_after = @worktree.server_databases
    end

    it "then both runs exit with code 0" do
      @setup_runs.each_with_index do |result, index|
        expect(result).to be_success, "bin/setup run ##{index + 1}: #{result.describe}"
      end
    end

    it "then the development databases wm84_dev_<worktree> (primary and queue) exist and are migrated" do
      development = migration_state("development")

      expect(development.keys).to include("primary", "queue")
      development.each do |name, state|
        expect(new_format_database?(state["database"], "dev")).to be(true),
          "development #{name} database #{state['database'].inspect} is not wm84_dev_<worktree>"
        expect(@databases_after).to include(state["database"])
        expect(state["loaded"]).to be(true), "development #{name} database has no schema"
        expect(state["pending"]).to be(false), "development #{name} database has pending migrations"
      end
    end

    it "then the test database wm84_test_<worktree> exists and is migrated" do
      test = migration_state("test")

      test.each do |name, state|
        expect(new_format_database?(state["database"], "test")).to be(true),
          "test #{name} database #{state['database'].inspect} is not wm84_test_<worktree>"
        expect(@databases_after).to include(state["database"])
        expect(state["loaded"]).to be(true), "test #{name} database has no schema"
        expect(state["pending"]).to be(false), "test #{name} database has pending migrations"
      end
    end

    # Only the databases of the sandbox are compared: other checkouts sharing
    # the PostgreSQL server may create or drop theirs meanwhile.
    it "then every PostgreSQL database present before the runs is still present after (none dropped)" do
      before_runs = @databases_before.select { |name| @worktree.identifies?(name) }

      expect(before_runs).to include(*legacy_databases)
      expect(before_runs - @databases_after).to be_empty,
        "databases dropped by bin/setup: #{(before_runs - @databases_after).inspect}"
    end
  end
end

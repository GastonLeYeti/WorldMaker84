require "spec_helper"
require_relative "../support/dev_environment/sandbox_worktree"

# Trello: "Aligner le nom des bases de développement sur wm84_<env>_<worktree>
# et durcir bin/dev / bin/doctor (DATABASE_URL, PORT)".
# A DATABASE_URL carrying a database name must never silently replace the
# database names derived from the worktree in development or test, while the
# production configuration keeps its behaviour. Only configurations are
# resolved: no database is created or written.
RSpec.describe "DATABASE_URL carrying a database name", :dev_environment do
  before(:all) do
    @worktree = DevEnvironment::SandboxWorktree.create("echo")
  end

  after(:all) do
    @worktree&.destroy
  end

  # Environment of the examples: a URL carrying the database name "somedb",
  # no other database-naming override.
  def env_with_database_name
    { "DATABASE_URL" => "postgres://localhost/somedb", "WORKTREE_SLUG" => "", "DATABASE_NAME_FORMAT" => "" }
  end

  # Either the command failed with a message naming DATABASE_URL, or every
  # resolved database is derived from the worktree: never "somedb".
  def expect_no_silent_fallback(rails_env)
    result, databases = @worktree.resolved_databases(rails_env, env: env_with_database_name)
    if result.success?
      expect(databases.values).not_to include("somedb"), "#{rails_env} silently uses somedb: #{databases.inspect}"
      databases.each do |name, database|
        expect(database).to start_with("wm84_"), "#{rails_env} #{name} database #{database.inspect}"
        expect(@worktree.identifies?(database)).to be(true),
          "#{rails_env} #{name} database #{database.inspect} is not derived from worktree #{@worktree.directory_name}"
      end
    else
      expect(result.output).to include("DATABASE_URL"), "failure must name DATABASE_URL: #{result.describe}"
    end
  end

  context "given `DATABASE_URL=postgres://localhost/somedb`, when `bin/rails runner` resolves the development " \
          "configurations (primary and queue, `configs_for(env_name: \"development\")`)" do
    it "then no resolved database is named somedb: either the command fails naming DATABASE_URL, " \
       "or the names are derived from the worktree" do
      expect_no_silent_fallback("development")
    end
  end

  context "given `DATABASE_URL=postgres://localhost/somedb`, when `bin/rails runner` resolves the test " \
          "configurations with RAILS_ENV=test" do
    it "then no resolved database is named somedb: either the command fails naming DATABASE_URL, " \
       "or the names are derived from the worktree" do
      expect_no_silent_fallback("test")
    end
  end

  context "given the production configuration (fake production variables), when " \
          "`configs_for(env_name: \"production\")` is read" do
    # Fake production variables allowing the application to boot.
    def production_env(extra = {})
      { "SECRET_KEY_BASE_DUMMY" => "1", "MAILER_SENDER" => "service@exemple.test", "MAILER_HOST" => "app.exemple.test",
        "WORLD_MAKER84_DATABASE_PASSWORD" => "fake-production-password",
        "DATABASE_URL" => nil }.merge(extra)
    end

    # Databases of the production configurations resolved with +env+.
    def production_databases(env)
      result = DevEnvironment.rails_runner(DevEnvironment::REPO_ROOT,
                                           DevEnvironment.resolved_databases_script("production"),
                                           rails_env: "production", env: env)
      expect(result).to be_success, result.describe
      JSON.parse(result.last_line)
    end

    it "then the database names are unchanged (world_maker84_production, _cache, _queue, _cable)" do
      expect(production_databases(production_env)).to eq(
        "primary" => "world_maker84_production",
        "cache" => "world_maker84_production_cache",
        "queue" => "world_maker84_production_queue",
        "cable" => "world_maker84_production_cable"
      )
    end

    it "then a DATABASE_URL carrying a database name is still accepted as before" do
      databases = production_databases(production_env("DATABASE_URL" => "postgres://localhost/somedb"))

      expect(databases["primary"]).to eq("somedb")
    end
  end
end

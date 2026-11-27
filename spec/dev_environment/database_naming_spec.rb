require "spec_helper"
require_relative "../support/dev_environment/sandbox_worktree"

# Trello: "Aligner le nom des bases de développement sur wm84_<env>_<worktree>
# et durcir bin/dev / bin/doctor (DATABASE_URL, PORT)".
# Development and test databases follow the settled format
# wm84_<env>_<worktree>, <env> being "dev" or "test" (docs/environnement-dev.md,
# ADR-18). The worktree directories used here ("demo_iso", "demo_iso2") need no
# normalisation, so the expected names are exact.
RSpec.describe "Development and test database names", :dev_environment do
  before(:all) do
    @demo_iso = DevEnvironment::SandboxWorktree.create("demoiso", directory_name: "demo_iso")
    @demo_iso2 = DevEnvironment::SandboxWorktree.create("demoiso2", directory_name: "demo_iso2")
  end

  after(:all) do
    [ @demo_iso, @demo_iso2 ].compact.each(&:destroy)
  end

  # No naming override: the names come from the worktree directory only.
  def default_naming_env
    { "WORKTREE_SLUG" => "", "DATABASE_NAME_FORMAT" => "", "DATABASE_URL" => nil }
  end

  # { "development" => { "primary" => ..., "queue" => ... }, "test" => { "primary" => ... } }
  def resolved_names(worktree)
    DevEnvironment::SandboxWorktree::RAILS_ENVS.to_h do |rails_env|
      result, databases = worktree.resolved_databases(rails_env, env: default_naming_env)
      expect(result).to be_success, result.describe
      [ rails_env, databases ]
    end
  end

  context "given a worktree named demo_iso, with WORKTREE_SLUG and DATABASE_NAME_FORMAT empty and no " \
          "DATABASE_URL, when the resolved databases are displayed (development, then RAILS_ENV=test)" do
    it "then the development primary database is wm84_dev_demo_iso" do
      expect(resolved_names(@demo_iso)["development"]["primary"]).to eq("wm84_dev_demo_iso")
    end

    it "then the test database is wm84_test_demo_iso" do
      expect(resolved_names(@demo_iso)["test"].values).to eq([ "wm84_test_demo_iso" ])
    end

    it "then the development queue database starts with wm84_dev_demo_iso and differs from the primary one" do
      development = resolved_names(@demo_iso)["development"]

      expect(development["queue"]).to start_with("wm84_dev_demo_iso")
      expect(development["queue"]).not_to eq(development["primary"])
    end

    it "then a second worktree demo_iso2 gets names all different from those of demo_iso" do
      names = resolved_names(@demo_iso).values.flat_map(&:values)
      other_names = resolved_names(@demo_iso2).values.flat_map(&:values)

      expect(other_names.size).to eq(names.size)
      expect(other_names & names).to be_empty, "shared names: #{(other_names & names).inspect}"
    end
  end

  context "given a healthy demo_iso worktree (after bin/setup), when `bin/doctor` then `bin/dev` is run" do
    before(:all) do
      expect(@demo_iso).to be_isolated,
        "databases #{@demo_iso.database_names.inspect} do not identify the worktree demo_iso; " \
        "refusing to run bin/setup against a shared database"
      setup = @demo_iso.run("bin/setup", env: default_naming_env, timeout: 600)
      expect(setup).to be_success, setup.describe
    end

    it "then bin/doctor displays the database name wm84_dev_demo_iso" do
      result = @demo_iso.run("bin/doctor", env: default_naming_env, timeout: 60)

      expect(result.output).to include("wm84_dev_demo_iso"), result.describe
    end

    it "then bin/dev displays the database name wm84_dev_demo_iso" do
      # bin/dev keeps serving: it is stopped once the timeout elapses.
      result = @demo_iso.run("bin/dev", env: default_naming_env, timeout: 45)

      expect(result.output).to include("wm84_dev_demo_iso"), result.describe
    end
  end

  context "given the repository, when world_maker84 is searched in bin/, lib/, config/worktree_identity.rb " \
          "and .env.example" do
    # Files of the checkout searched by the criterion.
    def searched_files
      Dir.glob("{bin,lib}/**/*", base: DevEnvironment::REPO_ROOT)
         .push("config/worktree_identity.rb", ".env.example")
         .select { |relative| File.file?(File.join(DevEnvironment::REPO_ROOT, relative)) }
    end

    # "file:line: text" of each line mentioning world_maker84 outside production.
    def development_or_test_mentions
      searched_files.flat_map do |relative|
        text = File.read(File.join(DevEnvironment::REPO_ROOT, relative), encoding: "UTF-8")
        next [] unless text.valid_encoding?

        text.lines.each_with_index.filter_map do |line, index|
          "#{relative}:#{index + 1}: #{line.strip}" if line.include?("world_maker84") && !line.include?("production")
        end
      end
    end

    it "then no occurrence describes a development or test database name" do
      expect(development_or_test_mentions).to be_empty
    end

    it "then .env.example documents the default wm84_<env>_<worktree>" do
      example = File.read(File.join(DevEnvironment::REPO_ROOT, ".env.example"))

      expect(example).to match(/wm84_(<env>|%\{short_env\})_(<worktree>|%\{slug\})/)
    end
  end
end

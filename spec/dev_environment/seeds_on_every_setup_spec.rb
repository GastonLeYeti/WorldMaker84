require "spec_helper"
require "json"
require_relative "../support/dev_environment/sandbox_worktree"

# Trello: "bin/dev : liens d'e-mail sur le port du worktree, repli de port
# reconnu par bin/doctor, seeds chargés à chaque bin/setup" (criteria 5 and 6).
# A disposable worktree whose db/seeds.rb prints a marker and creates a
# witness row idempotently, in a table of its own (no model needed).
RSpec.describe "seeds loaded on every bin/setup", :dev_environment do
  MARKER = "QA_SEED_MARKER".freeze

  SEEDS = <<~RUBY.freeze
    connection = ActiveRecord::Base.connection
    connection.execute("CREATE TABLE IF NOT EXISTS qa_seed_witness (label varchar PRIMARY KEY)")
    connection.execute("INSERT INTO qa_seed_witness (label) VALUES ('witness') ON CONFLICT DO NOTHING")
    puts "#{MARKER}"
  RUBY

  before(:all) do
    @worktree = DevEnvironment::SandboxWorktree.create("foxtrot")
    File.write(File.join(@worktree.path, "db/seeds.rb"), SEEDS)
  end

  after(:all) { @worktree&.destroy }

  def run_setup
    result = @worktree.run("bin/setup", timeout: 600)
    expect(result).to be_success, "bin/setup must exit with code 0: #{result.describe}"
    result
  end

  # Number of rows of the witness table in the +rails_env+ database, or nil
  # when the table does not exist there.
  def witness_rows(rails_env)
    ruby = <<~RUBY
      connection = ActiveRecord::Base.connection
      exists = connection.select_value("SELECT to_regclass('public.qa_seed_witness') IS NOT NULL")
      puts exists ? connection.select_value("SELECT COUNT(*) FROM qa_seed_witness") : "none"
    RUBY
    result = @worktree.rails_runner(ruby, rails_env: rails_env)
    expect(result).to be_success, result.describe
    result.last_line == "none" ? nil : result.last_line.to_i
  end

  context "given a worktree whose databases already exist, when `bin/setup` is run twice in a row" do
    it "then the seeds run at each of the two executions, both exit 0, and the witness exists exactly once" do
      expect(@worktree).to be_isolated

      first = run_setup
      second = run_setup

      expect(first.output.scan(MARKER).size).to eq(1), "seeds not run by the first setup: #{first.describe}"
      expect(second.output.scan(MARKER).size).to eq(1), "seeds not run by the second setup: #{second.describe}"
      expect(witness_rows("development")).to eq(1)
    end

    it "then the seeds are loaded in the development database of the worktree only, never in its test database" do
      run_setup

      expect(witness_rows("development")).to eq(1)
      expect(witness_rows("test")).to be_nil
    end
  end

  describe "docs/environnement-dev.md § Données de développement" do
    let(:section) do
      text = File.read(File.join(DevEnvironment::REPO_ROOT, "docs/environnement-dev.md"))
      text[/^## Données de développement.*?(?=^## )/m].to_s
    end

    it "states that bin/setup loads the seeds on every execution" do
      expect(section).to match(%r{bin/setup})
      expect(section).to match(/chaque (exécution|lancement|setup)/i)
    end

    it "states that seeds must be idempotent" do
      expect(section).to match(/idempot/i)
    end

    it "states that seeds are loaded in the development database only, not in the test database" do
      expect(section).to match(/(base|environnement) de test/i)
    end
  end
end

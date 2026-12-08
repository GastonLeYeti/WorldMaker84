require "rails_helper"
require "json"
require "yaml"

# Acceptance (ticket "Configurer Action Cable + squelette Vite/React"):
# Vite and the React island are installed, started by bin/dev and run in CI.
# Browser-level criteria (console without error, island mounted once across
# Turbo visits) are not automatable here: see the ticket comment.
RSpec.describe "Vite and React island skeleton" do
  include AccountsHelpers

  let(:package) { JSON.parse(read_repository_file("package.json")) }
  let(:dependencies) { package.fetch("dependencies", {}).merge(package.fetch("devDependencies", {})) }
  let(:workflow) { YAML.safe_load(read_repository_file(".github/workflows/ci.yml"), aliases: true) }
  let(:workflow_commands) do
    workflow.fetch("jobs").values.flat_map { |job| job.fetch("steps", []).filter_map { |step| step["run"] } }
  end

  describe "package.json" do
    it "is marked private (the island is never published)" do
      expect(package["private"]).to be(true)
    end

    it "depends on react, react-dom and react-konva" do
      expect(dependencies.keys).to include("react", "react-dom", "react-konva")
    end

    it "depends on vite" do
      expect(dependencies.keys).to include("vite")
    end

    it "defines the build, test and lint scripts" do
      expect(package.fetch("scripts").keys).to include("build", "test", "lint")
    end

    it "has a committed lockfile for reproducible CI installs" do
      lockfiles = %w[package-lock.json yarn.lock pnpm-lock.yaml].select { |name| Rails.root.join(name).exist? }

      expect(lockfiles).not_to be_empty
    end
  end

  describe "island sources" do
    it "has a demonstration component test under app/frontend" do
      tests = Rails.root.glob("app/frontend/**/*.test.{ts,tsx,js,jsx}")

      expect(tests).not_to be_empty
    end

    it "draws a react-konva canvas in the demonstration component" do
      sources = Rails.root.glob("app/frontend/**/*.{ts,tsx,js,jsx}").reject { |file| file.to_s.match?(/\.test\./) }

      expect(sources.map(&:read).join).to match(/from\s+["']react-konva["']/)
    end
  end

  describe "bin/dev" do
    it "starts the Vite development server next to Rails" do
      expect(read_repository_file("bin/dev")).to match(/vite/i)
    end

    it "announces the Vite address with its own port, not a shared fixed one" do
      source = read_repository_file("bin/dev")

      expect(source).to match(/vite/i)
      expect(source).not_to match(/vite[^\n]*\b3036\b/i), "Vite must use a port derived from the worktree"
    end
  end

  describe "Hotwire" do
    it "still loads Turbo and Stimulus (importmap kept, or bundled by Vite)" do
      sources = [ "config/importmap.rb", *Rails.root.glob("app/{javascript,frontend}/**/*.{js,ts,tsx}").map { |f| f.relative_path_from(Rails.root).to_s } ]
      content = sources.select { |path| Rails.root.join(path).exist? }.map { |path| Rails.root.join(path).read }.join

      expect(content).to include("@hotwired/turbo").and include("@hotwired/stimulus")
    end
  end

  describe "CI workflow" do
    it "installs the JS dependencies reproducibly" do
      expect(workflow_commands.join("\n")).to match(/npm ci|yarn install --frozen-lockfile|pnpm install --frozen-lockfile/)
    end

    it "builds the production Vite bundle" do
      expect(workflow_commands.join("\n")).to match(/npm run build|vite build|vite:build/)
    end

    it "runs the island test and the JS lint" do
      commands = workflow_commands.join("\n")

      expect(commands).to match(/npm (run )?test/)
      expect(commands).to match(/npm run lint/)
    end

    it "keeps the existing jobs (RSpec, Brakeman, bundler-audit, RuboCop)" do
      commands = workflow_commands.join("\n")

      expect(commands).to include("bundle exec rspec").and include("bin/brakeman").and include("bin/bundler-audit")
      expect(commands).to include("bin/rubocop")
    end

    it "sets up Node in every job that runs an npm command" do
      jobs = workflow.fetch("jobs").select { |_, job| job.fetch("steps", []).any? { |s| s["run"].to_s.match?(/\bnpm\b/) } }

      expect(jobs).not_to be_empty
      jobs.each do |name, job|
        uses = job["steps"].filter_map { |step| step["uses"] }
        expect(uses.grep(/actions\/setup-node/)).not_to be_empty, "job #{name} runs npm without setup-node"
      end
    end
  end
end

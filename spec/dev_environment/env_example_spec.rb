require "spec_helper"
require_relative "../support/dev_environment/sandbox_worktree"

# Trello: "[Prio 0] Mettre en place bin/dev avec isolation par worktree".
# Compares .env.example with the variables the application reads through ENV.
RSpec.describe ".env.example", :dev_environment do
  # Variables set by the Ruby/Rails/CI tooling itself rather than by the
  # developer: not expected in .env.example.
  def standard_variables
    %w[RAILS_ENV RACK_ENV BUNDLE_GEMFILE CI]
  end

  # Matches ENV["X"], ENV['X'], ENV.fetch("X"...), ENV.key?("X").
  def env_read_pattern
    /ENV(?:\[|\.fetch\(?|\.key\?\(|\.include\?\()\s*["']([A-Z][A-Z0-9_]*)["']/
  end

  # Names of the variables read through ENV in config/, bin/ and app/,
  # ignoring commented-out lines.
  def variables_read_by_application
    Dir.glob("{config,bin,app}/**/*", base: DevEnvironment::REPO_ROOT)
       .map { |relative| File.join(DevEnvironment::REPO_ROOT, relative) }
       .select { |file| File.file?(file) }
       .flat_map { |file| env_reads_in(file) }
       .uniq.sort - standard_variables
  end

  # Variable names read through ENV in one file (binary files skipped).
  def env_reads_in(file)
    text = File.read(file, encoding: "UTF-8")
    return [] unless text.valid_encoding?

    text.lines.reject { |line| line.lstrip.start_with?("#") }
        .flat_map { |line| line.scan(env_read_pattern).flatten }
  end

  # Lines of .env.example.
  def example_lines
    path = File.join(DevEnvironment::REPO_ROOT, ".env.example")
    expect(File.file?(path)).to be(true), ".env.example is missing"
    File.readlines(path, chomp: true)
  end

  # Entries of .env.example: { name:, value:, commented: } where +commented+
  # is true when the line carries an inline comment or the nearest non-blank
  # line above it is a comment.
  def example_entries
    previous = nil
    example_lines.filter_map do |line|
      entry = parse_assignment(line, previous)
      previous = line unless line.strip.empty?
      entry
    end
  end

  # Parses "NAME=value # comment" (optionally prefixed by export).
  def parse_assignment(line, previous_line)
    match = line.match(/\A\s*(?:export\s+)?([A-Z][A-Z0-9_]*)=(.*)\z/)
    return unless match

    value, inline_comment = match[2].split(/\s+#/, 2)
    {
      name: match[1],
      value: value.to_s.strip.delete_prefix('"').delete_suffix('"').delete_prefix("'").delete_suffix("'"),
      commented: !inline_comment.nil? || previous_line.to_s.lstrip.start_with?("#")
    }
  end

  # Tracked files of the repository.
  def tracked_files
    DevEnvironment.run(DevEnvironment::REPO_ROOT, "git", "ls-files", "-z").output.split("\0")
  end

  context "given the repository, when .env.example is compared with the variables read via ENV " \
          "in config/, bin/ and app/ (standard Rails variables excepted)" do
    it "then .env.example is versioned" do
      expect(tracked_files).to include(".env.example")
    end

    it "then each variable read via ENV is listed in .env.example" do
      listed = example_entries.map { |entry| entry[:name] }

      expect(variables_read_by_application - listed).to be_empty,
        "missing from .env.example: #{(variables_read_by_application - listed).join(', ')}"
    end

    it "then each variable of .env.example comes with a comment" do
      uncommented = example_entries.reject { |entry| entry[:commented] }.map { |entry| entry[:name] }

      expect(uncommented).to be_empty, "variables without a comment: #{uncommented.join(', ')}"
    end

    it "then no secret-like variable of .env.example carries a real value" do
      secret_like = /PASSWORD|SECRET|TOKEN|KEY|CREDENTIAL|DATABASE_URL/
      valued = example_entries.select { |entry| entry[:name].match?(secret_like) && !entry[:value].empty? }

      expect(valued.map { |entry| entry[:name] }).to be_empty
    end

    it "then .env is ignored by git and `git ls-files` returns no .env file" do
      ignored = DevEnvironment.run(DevEnvironment::REPO_ROOT, "git", "check-ignore", "--quiet", ".env")
      env_files = tracked_files.select { |file| File.basename(file).start_with?(".env") } - [ ".env.example" ]

      expect(ignored).to be_success, ".env is not ignored by git"
      expect(env_files).to be_empty
    end
  end
end

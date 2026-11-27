# Black-box helpers for the development-environment acceptance specs
# (bin/dev, bin/setup, bin/doctor, per-worktree isolation).
#
# These specs never load the Rails application: they drive the scripts of the
# checkout under test as child processes, exactly as a developer would from a
# terminal, so they do not depend on how the isolation is implemented.
require "bundler"
require "fileutils"
require "json"
require "open3"
require "securerandom"
require "tmpdir"

module DevEnvironment
  # Root of the checkout whose scripts are under test.
  REPO_ROOT = File.expand_path("../../..", __dir__)

  # Outcome of a child process: merged stdout/stderr, exit status, timeout flag.
  CommandResult = Struct.new(:output, :status, :timed_out, keyword_init: true) do
    # True when the process ended on its own with exit code 0.
    def success?
      !timed_out && status&.success?
    end

    # True when the process ended on its own with a non-zero exit code.
    def failed?
      !timed_out && !status.nil? && !status.success?
    end

    # Last non-blank output line (runner scripts print their answer last).
    def last_line
      output.lines.map(&:strip).reject(&:empty?).last.to_s
    end

    # Human-readable summary used in failure messages.
    def describe
      state = timed_out ? "timed out" : "exit #{status&.exitstatus.inspect}"
      "#{state}\n--- output ---\n#{output}"
    end
  end

  # Matches a raw Ruby backtrace frame such as "config/boot.rb:3:in `require'".
  RUBY_BACKTRACE_FRAME = /\S+\.rb:\d+:in [`']/

  # Matches a Ruby exception class name such as "URI::InvalidURIError" or
  # "ArgumentError", printed by an uncaught exception.
  RUBY_EXCEPTION_CLASS = /\b(?:[A-Z]\w*::)*[A-Z]\w*(?:Error|Exception)\b/

  # Seconds granted to the output reader after the command ended or was
  # killed: a process that left the group may keep the pipe open forever.
  OUTPUT_DRAIN_GRACE = 3

  # Seconds a sandbox waits for the lock of another run using the same name.
  NAME_LOCK_TIMEOUT = 600

  module_function

  # Runs +command+ in +dir+ outside the current Bundler context, merging +env+
  # (a nil value unsets the variable). The whole process group is killed when
  # +timeout+ seconds elapse, so servers started by the command never leak.
  def run(dir, *command, env: {}, timeout: 120)
    child_env = bundler_env_for(dir).merge("RAILS_ENV" => nil).merge(env)
    Bundler.with_unbundled_env do
      Open3.popen2e(child_env, *command, chdir: dir, pgroup: true) do |stdin, output, waiter|
        stdin.close
        collected = +""
        reader = Thread.new { collect_output(output, collected) }
        finished = waiter.join(timeout)
        terminate_group(waiter) unless finished
        drained = reader.join(OUTPUT_DRAIN_GRACE)
        reader.kill unless drained
        CommandResult.new(output: collected.dup.force_encoding(Encoding::UTF_8).scrub, status: finished && waiter.value, timed_out: !(finished && drained))
      end
    end
  end

  # Reads +io+ until EOF into +buffer+, so that whatever was read is still
  # available when the reader is abandoned.
  def collect_output(io, buffer)
    loop { buffer << io.readpartial(4096) }
  rescue EOFError, IOError
    nil
  end

  # Environment pointing a child process at the Gemfile of +dir+ while reusing
  # the gems installed for the current checkout (vendored path in CI included).
  def bundler_env_for(dir)
    env = { "BUNDLE_GEMFILE" => File.join(dir, "Gemfile") }
    env["BUNDLE_PATH"] = Bundler.bundle_path.parent.parent.to_s if vendored_bundle?
    env
  end

  # True when gems live in a configured bundle path rather than system gems.
  def vendored_bundle?
    Bundler.settings[:path] || Bundler.settings[:deployment]
  end

  # Sends TERM then KILL to the process group of +waiter+.
  def terminate_group(waiter)
    signal_group("TERM", waiter.pid)
    signal_group("KILL", waiter.pid) unless waiter.join(10)
    waiter.join
  end

  # Signals a process group, ignoring groups that already exited.
  def signal_group(signal, pid)
    Process.kill(signal, -pid)
  rescue Errno::ESRCH, Errno::EPERM
    nil
  end

  # Lowercase alphanumeric form of +text+, used to look for an identifier in a
  # database name whatever separators or case the implementation chose.
  def normalize(text)
    text.to_s.downcase.gsub(/[^a-z0-9]/, "")
  end

  # Runs a one-line Ruby expression through bin/rails runner in +dir+ and
  # returns the CommandResult (the value printed is its last line). +env+ adds
  # or unsets (nil) further variables.
  def rails_runner(dir, ruby, rails_env:, env: {}, timeout: 120)
    run(dir, "bin/rails", "runner", ruby, env: { "RAILS_ENV" => rails_env }.merge(env), timeout: timeout)
  end

  # Ruby printing, as JSON, the database of every configuration of
  # +rails_env+ ({ "primary" => "...", "queue" => "..." }).
  def resolved_databases_script(rails_env)
    "require 'json'; puts ActiveRecord::Base.configurations.configs_for(env_name: #{rails_env.inspect})" \
      ".to_h { |config| [config.name, config.database] }.to_json"
  end

  # Ruby connecting to the "postgres" maintenance database of the server of
  # the current configuration, then running +statement+ (Ruby using +connection+).
  def maintenance_script(statement)
    <<~RUBY
      config = ActiveRecord::Base.connection_db_config.configuration_hash.merge(database: "postgres")
      ActiveRecord::Base.establish_connection(config)
      connection = ActiveRecord::Base.connection
      #{statement}
    RUBY
  end

  # A disposable git worktree of the checkout under test, on its own branch,
  # whose directory and branch names both carry a unique readable token.
  class SandboxWorktree
    RAILS_ENVS = %w[development test].freeze

    attr_reader :token, :path, :branch

    # Creates a sandbox labelled +label+ (e.g. "alpha") mirroring the current
    # working tree, uncommitted and untracked (non-ignored) files included.
    # +directory_name+ imposes the exact name of the worktree directory (e.g.
    # "demo_iso"); by default it is "qa-<label><random hex>".
    def self.create(label, directory_name: nil)
      new(label, directory_name: directory_name).tap(&:materialize)
    end

    def initialize(label, directory_name: nil)
      @fixed_name = !directory_name.nil?
      unique = SecureRandom.hex(3)
      @token = directory_name ? DevEnvironment.normalize(directory_name) : "#{label}#{unique}"
      @parent_dir = Dir.mktmpdir("wm84-qa-")
      @path = File.join(@parent_dir, directory_name || "qa-#{@token}")
      @branch = "qa-probe/#{label}#{unique}"
    end

    # Name of the worktree directory (the default source of its identifier).
    def directory_name
      File.basename(path)
    end

    # Adds the git worktree, then mirrors the working tree of the checkout.
    def materialize
      acquire_name_lock
      result = DevEnvironment.run(REPO_ROOT, "git", "worktree", "add", "--quiet", "-b", branch, path, "HEAD")
      raise "git worktree add failed: #{result.describe}" unless result.success?

      mirror_working_tree
    end

    # Runs +command+ inside the sandbox.
    def run(*command, env: {}, timeout: 120)
      DevEnvironment.run(path, *command, env: env, timeout: timeout)
    end

    # Evaluates +ruby+ with bin/rails runner inside the sandbox.
    def rails_runner(ruby, rails_env:, env: {}, timeout: 120)
      DevEnvironment.rails_runner(path, ruby, rails_env: rails_env, env: env, timeout: timeout)
    end

    # Databases of every configuration of +rails_env+ as resolved by Rails
    # (e.g. { "primary" => "...", "queue" => "..." }); +env+ adds or unsets
    # variables. Returns [CommandResult, Hash or nil].
    def resolved_databases(rails_env, env: {})
      result = rails_runner(DevEnvironment.resolved_databases_script(rails_env), rails_env: rails_env, env: env)
      [ result, result.success? ? JSON.parse(result.last_line) : nil ]
    end

    # Names of all the databases of the local PostgreSQL server.
    def server_databases
      ruby = DevEnvironment.maintenance_script(
        "require 'json'; puts connection.select_values('SELECT datname FROM pg_database ORDER BY 1').to_json"
      )
      result = rails_runner(ruby, rails_env: "development")
      raise "cannot list PostgreSQL databases: #{result.describe}" unless result.success?

      JSON.parse(result.last_line)
    end

    # Creates the empty databases +names+ (existing ones are left untouched).
    def create_databases(*names)
      existing = "connection.select_values('SELECT datname FROM pg_database')"
      run_maintenance(names.map { |name| "connection.create_database(#{name.inspect}) unless #{existing}.include?(#{name.inspect})" })
    end

    # Drops the databases +names+ when they exist.
    def drop_databases_named(*names)
      run_maintenance(names.map { |name| "connection.drop_database(#{name.inspect})" })
    end

    # Database name Rails uses in +rails_env+ (the command of the ticket).
    def database_name(rails_env)
      result = rails_runner("puts ActiveRecord::Base.connection_db_config.database", rails_env: rails_env)
      raise "bin/rails runner failed in #{rails_env}: #{result.describe}" unless result.success?

      result.last_line
    end

    # Database names per environment, e.g. { "development" => "...", "test" => "..." }.
    def database_names
      @database_names ||= RAILS_ENVS.to_h { |rails_env| [ rails_env, database_name(rails_env) ] }
    end

    # True when +name+ carries this sandbox's readable token.
    def identifies?(name)
      DevEnvironment.normalize(name).include?(token)
    end

    # True only when every database of the sandbox is specific to it. Nothing
    # that writes to a database is ever run in the sandbox otherwise, so the
    # databases of real checkouts are never touched.
    def isolated?
      database_names.values.all? { |name| identifies?(name) }
    rescue RuntimeError
      false
    end

    # Drops the sandbox databases (when isolated), removes the worktree, its
    # branch and its temporary directory.
    def destroy
      drop_databases if isolated?
      DevEnvironment.run(REPO_ROOT, "git", "worktree", "remove", "--force", path)
      DevEnvironment.run(REPO_ROOT, "git", "branch", "-D", branch)
      FileUtils.rm_rf(@parent_dir)
    ensure
      release_name_lock
    end

    private

    # A sandbox whose directory name is imposed gets fixed database names and a
    # fixed port: two runs of the suite at the same time (several worktrees share
    # one PostgreSQL server) would drop each other's databases. An exclusive
    # lock, taken here and released by #destroy, serialises such sandboxes
    # across processes.
    def acquire_name_lock
      return unless @fixed_name

      @name_lock = File.open(File.join(Dir.tmpdir, "wm84-sandbox-#{@token}.lock"), File::RDWR | File::CREAT, 0o600)
      wait_for_name_lock
    end

    # Polls the lock until NAME_LOCK_TIMEOUT, then fails with a clear message
    # instead of waiting for another run forever.
    def wait_for_name_lock
      deadline = Process.clock_gettime(Process::CLOCK_MONOTONIC) + NAME_LOCK_TIMEOUT
      until @name_lock.flock(File::LOCK_EX | File::LOCK_NB)
        if Process.clock_gettime(Process::CLOCK_MONOTONIC) > deadline
          @name_lock.close
          raise "Sandbox #{@token} is locked by another run of the suite (waited #{NAME_LOCK_TIMEOUT} s on " \
                "#{File.join(Dir.tmpdir, "wm84-sandbox-#{@token}.lock")}); wait for it or stop it."
        end
        sleep 0.5
      end
    end

    # Releases the lock of #acquire_name_lock (no-op without one).
    def release_name_lock
      return unless @name_lock

      @name_lock.flock(File::LOCK_UN)
      @name_lock.close
      @name_lock = nil
    end

    # Runs the Ruby +statements+ against the maintenance database.
    def run_maintenance(statements)
      result = rails_runner(DevEnvironment.maintenance_script(statements.join("\n")), rails_env: "development")
      raise "PostgreSQL maintenance failed: #{result.describe}" unless result.success?
    end

    # Copies every tracked or untracked non-ignored file of the checkout into
    # the sandbox, and deletes tracked files removed from the checkout.
    def mirror_working_tree
      listing = DevEnvironment.run(REPO_ROOT, "git", "ls-files", "-z", "--cached", "--others", "--exclude-standard")
      listing.output.split("\0").each { |relative| mirror_file(relative) }
    end

    # Mirrors one path of the checkout into the sandbox.
    def mirror_file(relative)
      source = File.join(REPO_ROOT, relative)
      target = File.join(path, relative)
      if File.file?(source)
        FileUtils.mkdir_p(File.dirname(target))
        FileUtils.cp(source, target, preserve: true)
      elsif !File.exist?(source)
        FileUtils.rm_f(target)
      end
    end

    # Drops the development and test databases of the sandbox, ignoring errors.
    def drop_databases
      RAILS_ENVS.each do |rails_env|
        run("bin/rails", "db:drop", env: { "RAILS_ENV" => rails_env }, timeout: 120)
      end
    end
  end
end

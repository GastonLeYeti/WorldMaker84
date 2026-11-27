require "spec_helper"
require "tmpdir"
require_relative "../support/dev_environment/sandbox_worktree"

# Trello: "Specs locales bloquées : spec/dev_environment, spec/infra,
# spec/service_readiness, spec/production_hardening se terminent en local".
#
# Criterion 3: an external resource that never lets go must not block the
# example. Here the resource is a process that left the process group of the
# command (its own group, as a daemonised server would) while keeping the
# command's output pipe open: killing the command's group does not stop it.
RSpec.describe "Bounded waits of the development-environment helpers", :dev_environment do
  # Seconds given to the command before DevEnvironment.run gives up on it.
  let(:command_timeout) { 2 }
  # Seconds the escaped process keeps the output pipe open.
  let(:escaped_process_lifetime) { 45 }
  # Upper bound for the whole call: timeout + TERM/KILL grace + margin, well
  # below the lifetime of the escaped process.
  let(:maximum_call_duration) { 25 }

  around do |example|
    Dir.mktmpdir("wm84-bounded-wait") do |dir|
      @pid_file = File.join(dir, "escaped.pid")
      example.run
    ensure
      kill_escaped_process
    end
  end

  # Stops the escaped process so it never outlives the example.
  def kill_escaped_process
    return unless @pid_file && File.exist?(@pid_file)

    Process.kill("KILL", File.read(@pid_file).to_i)
  rescue Errno::ESRCH
    nil
  end

  # Ruby program that prints a marker, starts a long-lived process in a new
  # process group sharing its stdout, records its pid, then hangs.
  def command_leaving_an_escaped_process
    <<~RUBY
      $stdout.sync = true
      puts "marker-before-timeout"
      pid = Process.spawn("sleep", "#{escaped_process_lifetime}", pgroup: true)
      File.write(#{@pid_file.inspect}, pid.to_s)
      Process.detach(pid)
      sleep #{escaped_process_lifetime * 2}
    RUBY
  end

  # Runs the hanging command and returns [result, elapsed seconds].
  def run_hanging_command
    started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    result = DevEnvironment.run(Dir.tmpdir, RbConfig.ruby, "-e", command_leaving_an_escaped_process,
                                timeout: command_timeout)
    [ result, Process.clock_gettime(Process::CLOCK_MONOTONIC) - started ]
  end

  context "given a command whose output stays held by a process outside its process group, " \
          "when DevEnvironment.run reaches its timeout" do
    it "then the wait is bounded by an explicit delay: the call returns well before the external process ends" do
      _result, elapsed = run_hanging_command

      expect(elapsed).to be < maximum_call_duration,
                         "DevEnvironment.run waited #{elapsed.round(1)} s (bound #{maximum_call_duration} s): " \
                         "the output reader waits for every holder of the pipe"
    end

    it "then the example gets a clear failure: the result is flagged as timed out and keeps the output read so far" do
      result, _elapsed = run_hanging_command

      expect(result.timed_out).to be(true)
      expect(result.success?).to be(false)
      expect(result.describe).to include("timed out")
      expect(result.output).to include("marker-before-timeout")
    end
  end
end

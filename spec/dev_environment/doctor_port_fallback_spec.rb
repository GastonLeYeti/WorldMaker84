require "spec_helper"
require "socket"
require_relative "../support/dev_environment/sandbox_worktree"

# Trello: "bin/dev : liens d'e-mail sur le port du worktree, repli de port
# reconnu par bin/doctor, seeds chargés à chaque bin/setup" (criteria 3 and 4).
# bin/doctor announces the fallback port bin/dev will use, and only fails when
# bin/dev really could not start. It runs from the checkout under test, in the
# ambient (healthy) environment, as in doctor_spec.rb.
RSpec.describe "bin/doctor port diagnosis", :dev_environment do
  FALLBACK_ATTEMPTS = 20

  def default_port
    result = DevEnvironment.run(DevEnvironment::REPO_ROOT, "ruby", "-e",
                                'require_relative "config/worktree_identity"; puts WorktreeIdentity.default_port')
    expect(result).to be_success, result.describe
    result.last_line.to_i
  end

  def doctor(env = {})
    DevEnvironment.run(DevEnvironment::REPO_ROOT, "bin/doctor", env: { "PORT" => nil }.merge(env), timeout: 90)
  end

  def port_lines(result) = result.output.lines.grep(/port/i)

  # Occupies +ports+ on the loopback interface for the duration of the block.
  def occupying(*ports)
    servers = ports.filter_map do |port|
      TCPServer.new("127.0.0.1", port)
    rescue Errno::EADDRINUSE
      nil
    end
    yield
  ensure
    servers&.each(&:close)
  end

  context "given the default port of the worktree occupied, PORT empty and the rest of the environment healthy" do
    it "then bin/doctor prints no FAIL for the port, announces the fallback port bin/dev will use, and exits 0" do
      default = default_port
      occupying(default) do
        result = doctor

        expect(port_lines(result).grep(/FAIL/)).to be_empty, result.describe
        expect(result).to be_success, result.describe
        announced = port_lines(result).join[/\b(\d{4,5})\b/, 1].to_i
        expect(announced).to be > default
        expect(announced).to be <= default + FALLBACK_ATTEMPTS
      end
    end
  end

  context "given PORT explicitly set to an occupied port" do
    it "then bin/doctor prints FAIL for the port, naming it, and exits with a non-zero code" do
      occupied = TCPServer.new("127.0.0.1", 0)
      port = occupied.addr[1]
      begin
        result = doctor("PORT" => port.to_s)

        expect(port_lines(result).grep(/FAIL/).join).to include(port.to_s), result.describe
        expect(result).to be_failed, result.describe
      ensure
        occupied.close
      end
    end
  end

  context "given every port of the fallback range occupied and PORT empty" do
    it "then bin/doctor prints FAIL for the port, naming the port in cause, and exits with a non-zero code" do
      default = default_port
      occupying(*(default...(default + FALLBACK_ATTEMPTS)).to_a) do
        result = doctor

        expect(port_lines(result).grep(/FAIL/).join).to include(default.to_s), result.describe
        expect(result).to be_failed, result.describe
      end
    end
  end
end

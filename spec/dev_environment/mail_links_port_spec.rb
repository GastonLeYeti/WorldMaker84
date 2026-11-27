require "spec_helper"
require "socket"
require_relative "../support/dev_environment/sandbox_worktree"

# Trello: "bin/dev : liens d'e-mail sur le port du worktree, repli de port
# reconnu par bin/doctor, seeds chargés à chaque bin/setup" (criteria 1 and 2).
# In development, the port of the links generated in e-mails is the port
# bin/dev serves the application on (worktree port, fallback port or PORT).
RSpec.describe "e-mail link port in development", :dev_environment do
  before(:all) { @worktree = DevEnvironment::SandboxWorktree.create("echo") }
  after(:all) { @worktree&.destroy }

  # Default HTTP port of the sandbox worktree.
  def default_port
    result = @worktree.run("ruby", "-e", 'require_relative "config/worktree_identity"; puts WorktreeIdentity.default_port')
    expect(result).to be_success, result.describe
    result.last_line.to_i
  end

  # Port of the links as Rails resolves it in development in the sandbox.
  def mail_link_port(env = {})
    ruby = "puts Rails.application.config.action_mailer.default_url_options[:port].inspect"
    result = @worktree.rails_runner(ruby, rails_env: "development", env: { "PORT" => nil }.merge(env))
    expect(result).to be_success, result.describe
    result.last_line
  end

  # Port bin/dev announces on its "URL:" line (the server is killed at timeout).
  def announced_port(env = {})
    result = @worktree.run("bin/dev", env: { "PORT" => nil }.merge(env), timeout: 45)
    port = result.output[%r{URL:\s+http://localhost:(\d+)}, 1]
    expect(port).not_to be_nil, "bin/dev announced no URL: #{result.describe}"
    port
  end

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

  context "given a worktree whose default port is free and PORT empty" do
    it "then the port of the links equals the port bin/dev announces, and is never the hard-coded 3000" do
      expect(@worktree).to be_isolated

      links = mail_link_port

      expect(links).not_to eq("3000")
      expect(links).to eq(announced_port)
    end
  end

  context "given PORT=4123" do
    it "then the port of the links is 4123" do
      expect(mail_link_port("PORT" => "4123")).to eq("4123")
    end

    it "and bin/dev announces 4123 too" do
      expect(announced_port("PORT" => "4123")).to eq("4123")
    end
  end

  context "given the default port of the worktree occupied by another process and PORT empty" do
    it "then bin/dev starts on the next free port, announces it, and the links use that fallback port" do
      default = default_port
      occupying(default) do
        announced = announced_port

        expect(announced.to_i).to be > default
        expect(announced.to_i).to be <= default + 20
        expect(mail_link_port).to eq(announced)
      end
    end
  end
end

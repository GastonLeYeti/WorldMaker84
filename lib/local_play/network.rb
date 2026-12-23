require "ipaddr"
require "open3"
require "socket"

# Local play mode: the application runs on one computer and the other devices
# of the household (phones, tablets, TV) reach it over the home Wi-Fi.
#
# Plain Ruby (no Rails dependency): loaded by config/environments/production.rb
# and by bin/play.
module LocalPlay
  # Variable switching the production configuration to local play.
  FLAG = "WM84_LOCAL_PLAY".freeze

  # True when +env+ asks for the local play mode.
  def self.enabled?(env = ENV)
    env[FLAG].to_s.strip == "1"
  end

  # Host names and addresses allowed in local play mode: the mDNS (.local)
  # name of the computer and its private IPv4 addresses, and only those.
  module Network
    # Variable giving the allowed hosts explicitly (comma-separated), instead
    # of computing them at start-up.
    HOSTS_VARIABLE = "WM84_PLAY_HOSTS".freeze

    # Private IPv4 ranges (RFC 1918).
    PRIVATE_RANGES = %w[10.0.0.0/8 172.16.0.0/12 192.168.0.0/16].map { |range| IPAddr.new(range) }.freeze

    # One DNS label of a .local name: letters, digits, dashes.
    LOCAL_LABEL = /\A[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\z/

    # Raised when a host given through WM84_PLAY_HOSTS is neither a .local name
    # nor a private IPv4 address, or when no host can be found at all.
    class Invalid < StandardError; end

    module_function

    # Allowed hosts, from WM84_PLAY_HOSTS when set, otherwise computed from the
    # computer. Raises Invalid when the list is empty or holds a public host.
    def hosts(env = ENV)
      given = env[HOSTS_VARIABLE].to_s.split(",").map { |host| host.strip.downcase }.reject(&:empty?)
      list = given.empty? ? detected_hosts : given
      raise Invalid, "#{HOSTS_VARIABLE}: no .local name nor private address found; set it explicitly" if list.empty?

      rejected = list.reject { |host| allowed_host?(host) }
      raise Invalid, "#{HOSTS_VARIABLE} only accepts .local names and private IPv4 addresses (rejected: #{rejected.join(', ')})" if rejected.any?

      list.uniq
    end

    # True when +host+ is a .local name or a private IPv4 address.
    def allowed_host?(host)
      local_name?(host) || private_address?(host)
    end

    # True when +host+ is a well-formed name ending in ".local".
    def local_name?(host)
      labels = host.to_s.split(".", -1)
      labels.size >= 2 && labels.last == "local" && labels[0...-1].all? { |label| label.match?(LOCAL_LABEL) }
    end

    # True when +host+ is an IPv4 address of a private range.
    def private_address?(host)
      return false unless host.to_s.match?(/\A\d{1,3}(?:\.\d{1,3}){3}\z/)

      address = IPAddr.new(host)
      PRIVATE_RANGES.any? { |range| range.include?(address) }
    rescue IPAddr::InvalidAddressError
      false
    end

    # The .local name of the computer followed by its private IPv4 addresses.
    def detected_hosts
      [ local_host_name, *private_addresses ].compact
    end

    # mDNS name of the computer (e.g. "my-mac.local"), nil when unknown.
    def local_host_name
      label = macos_local_host_name || Socket.gethostname.to_s.split(".").first.to_s
      name = "#{label.downcase}.local"
      local_name?(name) ? name : nil
    end

    # Bonjour name configured in the macOS sharing settings, nil elsewhere.
    def macos_local_host_name
      output, status = Open3.capture2e("scutil", "--get", "LocalHostName")
      name = output.strip
      status.success? && !name.empty? ? name : nil
    rescue SystemCallError
      nil
    end

    # Private IPv4 addresses of the network interfaces of the computer.
    def private_addresses
      Socket.ip_address_list.select(&:ipv4_private?).map(&:ip_address).uniq
    end

    # Origins allowed to open the Action Cable connection: the allowed hosts
    # over plain HTTP, on any port.
    def cable_origins(hosts)
      hosts.map { |host| %r{\Ahttp://#{Regexp.escape(host)}(?::\d+)?\z} }
    end
  end
end

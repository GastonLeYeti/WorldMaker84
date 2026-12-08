require "socket"

module DevSupport
  # Local TCP port helpers for bin/dev and bin/doctor.
  module Ports
    # How many ports after the preferred one bin/dev tries when it is taken.
    FALLBACK_ATTEMPTS = 20

    VALID_PORTS = (1..65_535)

    INVALID_PORT_MESSAGE = "PORT must be a whole number between #{VALID_PORTS.min} and #{VALID_PORTS.max}".freeze

    # Raised when the PORT variable is not a usable TCP port number.
    class Invalid < StandardError; end

    module_function

    # Port number given by +value+ (the PORT variable), nil when it is unset
    # or blank; raises Invalid when it is not a valid TCP port number.
    def parse(value)
      text = value.to_s.strip
      return nil if text.empty?

      port = text.match?(/\A\d+\z/) ? text.to_i : nil
      raise Invalid, INVALID_PORT_MESSAGE unless VALID_PORTS.cover?(port)

      port
    end

    # True when nothing listens on +port+ of the loopback interface.
    def free?(port)
      TCPServer.new("127.0.0.1", port).close
      true
    rescue Errno::EADDRINUSE, Errno::EACCES
      false
    end

    # HTTP port bin/dev serves the application on: the port requested by
    # +value+ (the PORT variable) when set, otherwise the first free port from
    # +preferred+; nil when no port is free. A PORT set by bin/dev itself is
    # the port of the running server, so the default port being taken by that
    # very server never triggers a second fallback. Raises Invalid when +value+
    # is not a valid port number.
    def http_port(value, preferred)
      parse(value) || first_free_from(preferred)
    end

    # Port of the links generated in development e-mails: the port bin/dev
    # serves the application on. An unusable PORT or a fully taken range leave
    # +preferred+, since bin/dev refuses to start in both cases.
    def mail_link_port(value, preferred)
      http_port(value, preferred) || preferred
    rescue Invalid
      preferred
    end

    # First free port starting at +preferred+ (never +except+), or nil when
    # all are taken.
    def first_free_from(preferred, except: nil)
      (preferred...(preferred + FALLBACK_ATTEMPTS)).find { |port| port != except && free?(port) }
    end
  end
end

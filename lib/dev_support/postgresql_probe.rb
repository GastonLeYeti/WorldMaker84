require "pg"

module DevSupport
  # Checks that the PostgreSQL server of a database configuration answers,
  # and describes where it was looked for. Used by bin/dev and bin/doctor to
  # fail with a readable message instead of a Ruby exception trace.
  class PostgresqlProbe
    DEFAULT_PORT = 5432
    CONNECT_TIMEOUT_SECONDS = 5
    # Maintenance database present on every PostgreSQL server: the server is
    # probed even before the databases of the worktree are created.
    MAINTENANCE_DATABASE = "postgres".freeze

    Result = Struct.new(:reachable, :message, keyword_init: true)

    # +configuration_hash+ is an Active Record database configuration hash.
    def initialize(configuration_hash)
      @config = configuration_hash
    end

    # Connects once to the server and reports the outcome.
    def call
      PG.connect(**connection_params).close
      Result.new(reachable: true, message: "PostgreSQL reachable at #{location}")
    rescue PG::Error => error
      Result.new(reachable: false, message: "PostgreSQL unreachable at #{location}: #{error.message.strip.lines.first&.strip}")
    end

    # "host 127.0.0.1, port 5432" (the local socket when no host is configured).
    def location
      host = @config[:host].to_s.empty? ? "local socket" : @config[:host]
      "host #{host}, port #{@config[:port] || DEFAULT_PORT}"
    end

    private

    # libpq connection parameters taken from the configuration.
    def connection_params
      {
        host: @config[:host],
        port: @config[:port],
        user: @config[:username],
        password: @config[:password],
        dbname: MAINTENANCE_DATABASE,
        connect_timeout: CONNECT_TIMEOUT_SECONDS
      }.compact
    end
  end
end

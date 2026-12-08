require "uri"

module DevSupport
  # Checks the DATABASE_URL of the development and test environments. It only
  # provides the connection (host, port, user, password): the database names
  # are derived from the worktree (config/worktree_identity.rb), and a database
  # name in the URL would silently replace them, so that several worktrees
  # would share one database.
  #
  # Plain Ruby (no Rails dependency): used by config/application.rb and by the
  # bin/ scripts before the application boots. Messages never contain the URL,
  # which may carry a password.
  module DatabaseUrl
    # Raised when DATABASE_URL cannot be used in development or test.
    class Invalid < StandardError; end

    MALFORMED_MESSAGE = "DATABASE_URL is malformed: it is not a valid connection URL " \
                        "(its value is not displayed, as it may contain a password)".freeze

    DATABASE_NAME_MESSAGE = "DATABASE_URL must not carry a database name: in development and test, " \
                            "database names are derived from the worktree (wm84_<env>_<worktree>). " \
                            "Keep only the connection in the URL, e.g. postgres://localhost:5432".freeze

    # Query parameters through which a URL can also name a database.
    DATABASE_NAME_PARAMETERS = %w[database dbname].freeze

    module_function

    # Raises Invalid when +url+ is set but malformed or carries a database
    # name; an unset or blank +url+ is valid (local socket, current OS user).
    def verify!(url)
      return if url.to_s.strip.empty?

      uri = parse(url.strip)
      raise Invalid, DATABASE_NAME_MESSAGE if database_name?(uri)
    end

    # URI of +url+; raises Invalid, without the URL, when it cannot be parsed.
    def parse(url)
      uri = URI.parse(url)
      raise_malformed if uri.scheme.nil?

      uri
    rescue URI::Error
      raise_malformed
    end

    # True when +uri+ names a database, in its path (postgres://host/name), in
    # its opaque part (postgres:name) or in its query (?database=name).
    def database_name?(uri)
      location = uri.opaque ? uri.opaque.split("?", 2).first : uri.path
      !location.to_s.delete_prefix("/").empty? || database_name_parameter?(uri.query)
    end

    # True when the +query+ of a URL sets a database name parameter.
    def database_name_parameter?(query)
      return false if query.to_s.empty?

      URI.decode_www_form(query).any? { |name, value| DATABASE_NAME_PARAMETERS.include?(name) && !value.empty? }
    rescue ArgumentError
      raise_malformed
    end

    # Raises Invalid for a malformed URL without keeping the parsing error as
    # its cause: that error quotes the URL, and error reports print causes.
    def raise_malformed
      raise Invalid, MALFORMED_MESSAGE, cause: nil
    end
  end
end

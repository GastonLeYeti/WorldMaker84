require "digest"
require "zlib"

# Per-worktree identity of a development checkout: several checkouts work in
# parallel, each in its own git worktree, against the same local PostgreSQL
# instance. Every worktree derives from its own slug the names of its databases
# and its default HTTP port, so that no two worktrees share either.
#
# Plain Ruby (no Rails dependency): loaded by config/application.rb before
# config/database.yml is evaluated, and by the bin/ scripts.
module WorktreeIdentity
  ROOT = File.expand_path("..", __dir__)

  # Database name template, wm84_<env>_<worktree> (docs/environnement-dev.md).
  # %{env} is the Rails environment (development, test), %{short_env} its
  # short form (dev, test), %{slug} the worktree slug. Overridable with
  # DATABASE_NAME_FORMAT.
  DEFAULT_DATABASE_NAME_FORMAT = "wm84_%{short_env}_%{slug}".freeze

  SHORT_ENV_NAMES = { "development" => "dev", "test" => "test" }.freeze

  # PostgreSQL truncates identifiers beyond 63 bytes; a long slug is shortened
  # and suffixed with a digest to stay unique. 40 characters leave room for
  # the longest name, "wm84_development_<slug>_queue" with a custom format.
  MAX_SLUG_LENGTH = 40
  SLUG_DIGEST_LENGTH = 6

  # Default HTTP ports are spread over this range by a hash of the slug.
  PORT_RANGE_START = 3100
  PORT_RANGE_SIZE = 900

  # The Vite dev server of a worktree listens above its HTTP port, outside the
  # range of the HTTP ports so that two worktrees never collide.
  VITE_PORT_OFFSET = 1000

  module_function

  # Readable identifier of the worktree: WORKTREE_SLUG when set, otherwise the
  # name of the worktree directory; lowercase, keeping letters, digits and
  # dashes, any other run of characters turned into one underscore.
  def slug
    raw = ENV.fetch("WORKTREE_SLUG", "").strip
    raw = File.basename(ROOT) if raw.empty?
    shorten(trim_separators(raw.downcase.gsub(/[^a-z0-9-]+/, "_")))
  end

  # Name of the database of +rails_env+, optionally suffixed for a secondary
  # database such as "queue".
  def database_name(rails_env, suffix = nil)
    base = format(database_name_format, env: rails_env, short_env: SHORT_ENV_NAMES.fetch(rails_env, rails_env), slug: slug)
    [ base, suffix ].compact.join("_")
  end

  # Default HTTP port of the worktree, stable across runs.
  def default_port
    PORT_RANGE_START + (Zlib.crc32(slug) % PORT_RANGE_SIZE)
  end

  # Default port of the Vite dev server of the worktree, stable across runs.
  def default_vite_port
    default_port + VITE_PORT_OFFSET
  end

  # Template used by database_name.
  def database_name_format
    value = ENV.fetch("DATABASE_NAME_FORMAT", "").strip
    value.empty? ? DEFAULT_DATABASE_NAME_FORMAT : value
  end

  # Keeps +text+ readable but bounded: long values keep their beginning and
  # gain a short digest of the whole value.
  def shorten(text)
    return text if text.length <= MAX_SLUG_LENGTH

    digest = Digest::SHA256.hexdigest(text)[0, SLUG_DIGEST_LENGTH]
    "#{trim_separators(text[0, MAX_SLUG_LENGTH - SLUG_DIGEST_LENGTH - 1])}_#{digest}"
  end

  # +text+ without leading or trailing underscores and dashes.
  def trim_separators(text)
    text.gsub(/\A[_-]+|[_-]+\z/, "")
  end
end

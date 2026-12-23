require_relative "boot"
require_relative "worktree_identity"
require_relative "../lib/dev_support/database_url"
require_relative "../lib/dev_support/ports"
require_relative "../lib/local_play/network"

require "rails"
require_relative "../lib/middleware/request_body_limit"

# In development and test, DATABASE_URL gives the connection only: a database
# name in it would silently replace the per-worktree names of
# config/database.yml. Production is not concerned.
DevSupport::DatabaseUrl.verify!(ENV["DATABASE_URL"]) if Rails.env.local?

# Pick the frameworks you want:
require "active_model/railtie"
require "active_job/railtie"
require "active_record/railtie"
require "active_storage/engine"
require "action_controller/railtie"
require "action_mailer/railtie"
require "action_mailbox/engine"
require "action_text/engine"
require "action_view/railtie"
require "action_cable/engine"
# require "rails/test_unit/railtie"

# Require the gems listed in Gemfile, including any gems
# you've limited to :test, :development, or :production.
Bundler.require(*Rails.groups)

module WorldMaker84
  class Application < Rails::Application
    # Initialize configuration defaults for originally generated Rails version.
    config.load_defaults 8.1

    # Interface texts are in French (config/locales/*.fr.yml), never hardcoded.
    config.i18n.default_locale = :fr
    config.i18n.available_locales = %i[fr en]

    # Please, add to the `ignore` list any other `lib` subdirectories that do
    # not contain `.rb` files, or that should not be reloaded or eager loaded.
    # Common ones are `templates`, `generators`, or `middleware`, for example.
    config.autoload_lib(ignore: %w[assets tasks dev_support local_play middleware])

    # Refuse request bodies above RequestBodyLimit::MAX_BYTES (413) before any body parsing.
    config.middleware.insert_before Rack::MethodOverride, RequestBodyLimit

    # Configuration for the application, engines, and railties goes here.
    #
    # These settings can be overridden in specific environments using the files
    # in config/environments, which are processed later.
    #
    # config.time_zone = "Central Time (US & Canada)"
    # config.eager_load_paths << Rails.root.join("extras")

    # Address of the public showcase site (static pages published from site/); the home page links to it.
    config.x.showcase_url = ENV["SHOWCASE_URL"].presence || "https://gastonleyeti.github.io/WorldMaker84/"

    # Don't generate system test files.
    config.generators.system_tests = nil

    # Lookbook previews of the design system components (development catalogue).
    config.view_component.previews.paths = [ Rails.root.join("spec/components/previews").to_s ]
    config.view_component.previews.default_layout = "application"
    # Preview routes exist in development only (see config/environments/development.rb).
    config.view_component.previews.enabled = false
  end
end

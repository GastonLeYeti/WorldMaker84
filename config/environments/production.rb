require "active_support/core_ext/integer/time"
require_relative "../../lib/local_play/network"

# Local play mode (WM84_LOCAL_PLAY=1, started by bin/play): the application
# runs on one computer of the household and is reached over the home network
# in plain HTTP. Only the transport settings below differ; CSRF, Pundit and the
# security headers stay as in any production deployment.
local_play = LocalPlay.enabled?

Rails.application.configure do
  # Settings specified here will take precedence over those in config/application.rb.

  # Code is not reloaded between requests.
  config.enable_reloading = false

  # Eager load code on boot for better performance and memory savings (ignored by Rake tasks).
  config.eager_load = true

  # Full error reports are disabled.
  config.consider_all_requests_local = false

  # Turn on fragment caching in view templates.
  config.action_controller.perform_caching = true

  # Cache assets for far-future expiry since they are all digest stamped.
  config.public_file_server.headers = { "cache-control" => "public, max-age=#{1.year.to_i}" }

  # Enable serving of images, stylesheets, and JavaScripts from an asset server.
  # config.asset_host = "http://assets.example.com"

  # Store uploaded files on the local file system (see config/storage.yml for options).
  config.active_storage.service = :local

  # Assume all access to the app is happening through a SSL-terminating reverse proxy.
  # assume_ssl stays off on purpose: it would treat every request as HTTPS and
  # disable the redirect below. The hosting proxy is expected to send
  # X-Forwarded-Proto, which force_ssl relies on (hosting is still undecided).

  # Force all access to the app over SSL, use Strict-Transport-Security, and use secure cookies.
  config.force_ssl = true

  # Skip http-to-https redirect for the default health check endpoint.
  # The proxy health probe is made over plain HTTP and must not be redirected.
  config.ssl_options = { redirect: { exclude: ->(request) { request.path == "/up" } } }

  # Log to STDOUT with the current request id as a default log tag.
  config.log_tags = [ :request_id ]
  config.logger   = ActiveSupport::TaggedLogging.logger(STDOUT)

  # Change to "debug" to log everything (including potentially personally-identifiable information!).
  config.log_level = ENV.fetch("RAILS_LOG_LEVEL", "info")

  # Prevent health checks from clogging up the logs.
  config.silence_healthcheck_path = "/up"

  # Don't log any deprecations.
  config.active_support.report_deprecations = false

  # Replace the default in-process memory cache store with a durable alternative.
  config.cache_store = :solid_cache_store

  # Replace the default in-process and non-durable queuing backend for Active Job.
  config.active_job.queue_adapter = :solid_queue
  config.solid_queue.connects_to = { database: { writing: :queue } }

  # Ignore bad email addresses and do not raise email delivery errors.
  # Set this to true and configure the email server for immediate delivery to raise delivery errors.
  # config.action_mailer.raise_delivery_errors = false

  # Set host to be used by links generated in mailer templates.
  # MAILER_HOST (host name only, mandatory in production) comes from the
  # environment: the application refuses to start without it.
  mailer_host = ENV["MAILER_HOST"].to_s.strip
  raise "MAILER_HOST must be set to the public host name of the application (e.g. app.your-domain) in production" if mailer_host.empty?

  config.action_mailer.default_url_options = { host: mailer_host, protocol: "https" }

  # Specify outgoing SMTP server. Remember to add smtp/* credentials via bin/rails credentials:edit.
  # config.action_mailer.smtp_settings = {
  #   user_name: Rails.application.credentials.dig(:smtp, :user_name),
  #   password: Rails.application.credentials.dig(:smtp, :password),
  #   address: "smtp.example.com",
  #   port: 587,
  #   authentication: :plain
  # }

  # Enable locale fallbacks for I18n (makes lookups for any locale fall back to
  # the I18n.default_locale when a translation cannot be found).
  config.i18n.fallbacks = true

  # Do not dump schema after migrations.
  config.active_record.dump_schema_after_migration = false

  # Only use :id for inspections in production.
  config.active_record.attributes_for_inspect = [ :id ]

  # Local play overrides, applied only with WM84_LOCAL_PLAY=1 (the hosting
  # settings above stay as they are):
  # - plain HTTP over the home network, which has no certificate: no SSL
  #   redirect, no Strict-Transport-Security, no Secure cookie, e-mail links in http;
  # - no mail server: e-mails are never sent;
  # - only the .local name of the computer and its private addresses are
  #   accepted, as Host and as Action Cable origin.
  if local_play
    config.force_ssl = false
    config.action_mailer.default_url_options = config.action_mailer.default_url_options.merge(protocol: "http")
    config.action_mailer.perform_deliveries = false

    play_hosts = LocalPlay::Network.hosts
    config.hosts = play_hosts
    config.host_authorization = { exclude: ->(request) { request.path == "/up" } }
    config.action_cable.allowed_request_origins = LocalPlay::Network.cable_origins(play_hosts)
  end

  # Enable DNS rebinding protection and other `Host` header attacks.
  # config.hosts = [
  #   "example.com",     # Allow requests from example.com
  #   /.*\.example\.com/ # Allow requests from subdomains like `www.example.com`
  # ]
  #
  # Skip DNS rebinding protection for the default health check endpoint.
  # config.host_authorization = { exclude: ->(request) { request.path == "/up" } }
end

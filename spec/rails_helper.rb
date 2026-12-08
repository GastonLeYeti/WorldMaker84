# Rails-aware RSpec configuration: require this file from every spec that
# needs the application (request, model, job, channel specs...).
require "spec_helper"
ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
# Prevent database truncation if the environment is production.
abort("The Rails environment is running in production mode!") if Rails.env.production?
require "rspec/rails"

# Rails 8 loads routes lazily when eager loading is off (local runs; CI eager
# loads), and Devise only wires its Warden strategies once the routes are
# loaded. Without this, the first request of a process can be answered as
# "unauthenticated" instead of "invalid credentials", which made example
# order decide the outcome of the non-disclosure specs.
Rails.application.reload_routes_unless_loaded

# Shared helpers, matchers and shared examples live in spec/support/.
Rails.root.glob("spec/support/**/*.rb").sort_by(&:to_s).each { |file| require file }

# Keep the test database schema in sync with db/schema.rb.
begin
  ActiveRecord::Migration.maintain_test_schema!
rescue ActiveRecord::PendingMigrationError => e
  abort e.to_s.strip
end

RSpec.configure do |config|
  config.fixture_paths = [ Rails.root.join("spec/fixtures") ]

  # Each example runs inside a transaction rolled back at the end.
  config.use_transactional_fixtures = true

  config.include FactoryBot::Syntax::Methods

  config.filter_rails_from_backtrace!
end

# The rate limit counters live in Rails.cache, which is a memory store in the
# test environment: reset it before every example so that requests sent by one
# example never count against the 10-per-3-minutes limit of another.
RSpec.configure do |config|
  config.before { Rails.cache.clear }
end

# Brute force protection (ADR-10): at most 10 requests per 3 minutes and per IP
# address on sign-in, sign-up and password reset request. Beyond, the request is
# refused with 429 before being processed. Each action counts separately (the
# counter is scoped by controller). Counters live in Rails.cache.
#
# The callback is prepended so that it runs before Devise's own filters (for
# instance require_no_authentication, which redirects a signed-in visitor).
module DeviseRateLimited
  extend ActiveSupport::Concern

  LIMIT = 10
  PERIOD = 3.minutes

  included do
    prepend_before_action :throttle_by_ip, only: :create
  end

  private

  # Counts the request for the caller's IP and answers 429 once over the limit.
  def throttle_by_ip
    rate_limiting(to: LIMIT, within: PERIOD, by: -> { request.remote_ip },
                  with: -> { head :too_many_requests },
                  store: cache_store, name: nil, scope: controller_path)
  end
end

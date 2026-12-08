# Helpers for the Devise hardening specs (lockable, rate limiting by IP).
#
# Contract asked of the developer (stated in the ticket comment): the rate
# limit counters live in Rails.cache or in Rack::Attack's cache, and that
# store counts in the test environment (a memory store, not :null_store), so
# that `Rails.cache.clear` resets them between examples.
module LockableHelpers
  PASSWORD = "correct horse battery staple".freeze

  def valid_password = PASSWORD

  def reset_rate_limits
    Rails.cache.clear
    Rack::Attack.cache.store.clear if defined?(Rack::Attack) && Rack::Attack.cache.store.respond_to?(:clear)
  end

  def pseudo_attributes
    column = (User.column_names & %w[pseudo nickname username]).first
    column ? { column => "Tester" } : {}
  end

  def create_account(email: "player@example.test")
    User.create!({ email: email, password: PASSWORD }.merge(pseudo_attributes))
  end

  # Extra field of the sign-up form (the pseudo) when the application has one.
  # The access card holds several forms: only the one posting to /users counts.
  def sign_up_extras
    get "/users/sign_up"
    names = Nokogiri::HTML(response.body).css("form[action='/users'] input[name^='user[']").map { |input| input["name"][/user\[(\w+)\]/, 1] }
    extra = (names - %w[email password password_confirmation]).first
    extra ? { extra => "Tester" } : {}
  end

  # POST to the sign-in form from the given IP address.
  def attempt_sign_in(email, password, ip:)
    post "/users/sign_in", params: { user: { email: email, password: password } }, env: { "REMOTE_ADDR" => ip }
  end

  def sign_up(email, ip:, extras: {})
    post "/users", params: { user: { email: email, password: PASSWORD, password_confirmation: PASSWORD }.merge(extras) },
                   env: { "REMOTE_ADDR" => ip }
  end

  def request_reset(email, ip:)
    post "/users/password", params: { user: { email: email } }, env: { "REMOTE_ADDR" => ip }
  end

  # Fresh, unique IP address (documentation range) per call.
  def fresh_ip
    @ip_counter = (@ip_counter || 0) + 1
    "203.0.113.#{@ip_counter}"
  end

  # What a visitor can observe of a response, without per-request tokens.
  def observable(response)
    body = response.body.gsub(/value="[^"]*"/, 'value=""').gsub(/content="[^"]*"/, 'content=""')
                        .gsub(/nonce="[^"]*"/, 'nonce=""')
    [ response.status, response.location, body ]
  end

  def signed_in?
    get "/users/sign_in"
    response.redirect?
  end
end

RSpec.configure { |config| config.include LockableHelpers, type: :lockable }

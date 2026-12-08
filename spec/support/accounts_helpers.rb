# Helpers shared by the account specs (Devise installation).
#
# They never reference `User` at load time, so that a missing model makes the
# examples fail (feature absent) instead of breaking the whole suite load.
module AccountsHelpers
  # A password that satisfies any reasonable Devise length rule.
  def valid_password
    "correct horse battery staple"
  end

  # Creates a persisted user through the model, bypassing the HTTP layer.
  def create_user(email: "player@example.com", password: valid_password)
    User.create!(pseudo: "Player", email: email, password: password, password_confirmation: password)
  end

  # Signs in through the real form endpoint (no Devise test helper).
  def sign_in_via_form(email:, password: valid_password)
    post "/users/sign_in", params: { user: { email: email, password: password } }
  end

  # True when the current session is recognised as signed in: Devise redirects
  # a signed-in user away from the sign-in form and serves it to an anonymous one.
  def signed_in?
    get "/users/sign_in"
    response.redirect?
  end

  # Extracts the CSRF token rendered in the page, in the form posting to
  # `action` when given (the access card holds several forms).
  def csrf_token_from(path, action: nil)
    get path
    return response.body[/name="authenticity_token" value="([^"]+)"/, 1] unless action

    Nokogiri::HTML(response.body).at_css("form[action='#{action}'] input[name=authenticity_token]")&.[]("value")
  end

  # Runs the block with CSRF protection enabled, as in production.
  def with_forgery_protection
    original = ActionController::Base.allow_forgery_protection
    ActionController::Base.allow_forgery_protection = true
    yield
  ensure
    ActionController::Base.allow_forgery_protection = original
  end

  # Reads a repository file, failing with a clear message when it is absent.
  def read_repository_file(relative_path)
    path = Rails.root.join(relative_path)
    expect(path).to exist, "#{relative_path} is missing"
    path.read
  end

  # Source lines of a Ruby file that are not comments.
  def code_lines(relative_path)
    read_repository_file(relative_path).lines.reject { |line| line.strip.start_with?("#") }
  end
end

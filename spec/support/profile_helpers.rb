# Helpers for the profile page specs. The route, the form actions and the field
# names are discovered from the application, so that the developer picks them.
#
# Contract asked of the developer (stated in the ticket comment):
# - a singular GET route for the profile page, outside /users (Devise), with no
#   account identifier in its path, matching profil|profile|account|compte;
# - the page carries the form(s) editing the pseudo, the e-mail and the
#   password, whose fields are named user[pseudo|nickname|username],
#   user[email], user[current_password], user[password] and
#   user[password_confirmation] (the `user[...]` prefix is free: only the
#   suffix is matched);
# - the page shows the pseudo and the readable identifier of the account.
module ProfileHelpers
  PASSWORD = "correct horse battery staple".freeze

  def profile_path
    Rails.application.routes.routes
         .select { |route| route.verb.to_s.include?("GET") }
         .map { |route| route.path.spec.to_s.sub("(.:format)", "") }
         .reject { |path| path.start_with?("/users") || path.include?(":") }
         .find { |path| path.match?(/profil|profile|account|compte/) }
  end

  def pseudo_column = (User.column_names & %w[pseudo nickname username]).first

  def readable_id_column(user)
    user.attributes.find { |_, value| value.to_s.match?(/\A#.{3}-[0-9]{4}\z/) }&.first
  end

  def create_account(pseudo: "Gaston", email: "g#{SecureRandom.hex(4)}@example.test")
    raise "users has no pseudo column" unless pseudo_column

    User.create!(email: email, password: PASSWORD, pseudo_column => pseudo)
  end

  def sign_in_account(user)
    post "/users/sign_in", params: { user: { email: user.email, password: PASSWORD } }
  end

  # Fields of every form of the profile page: [{ action:, names: [...] }].
  def profile_forms
    get profile_path
    Nokogiri::HTML(response.body).css("form").map do |form|
      { action: form["action"].presence || profile_path,
        names: form.css("input[name], textarea[name], select[name]").map { |field| field["name"] } }
    end
  end

  # [action, input name] of the field whose name ends with `suffix`.
  def profile_field(suffix_pattern)
    profile_forms.each do |form|
      name = form[:names].find { |candidate| candidate.match?(suffix_pattern) }
      return [ form[:action], name ] if name
    end
    nil
  end

  def pseudo_field = profile_field(/\[(pseudo|nickname|username)\]\z|\A(pseudo|nickname|username)\z/)
  def email_field = profile_field(/\[email\]\z|\Aemail\z/)
  def current_password_field = profile_field(/\[?current_password\]?\z/)
  def new_password_field = profile_field(/(?<!current_)password\]?\z/)

  def confirmation_name(name) = name.sub(/password(\]?)\z/, 'password_confirmation\1')

  def update_profile(action, params)
    patch action, params: params
  end

  def snapshot(user) = User.find(user.id).attributes
end

RSpec.configure { |config| config.include ProfileHelpers, type: :profile }

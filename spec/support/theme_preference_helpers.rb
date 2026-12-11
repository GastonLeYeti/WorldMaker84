# Helpers for the account theme preference specs. The column name, the route and
# the field name are discovered, so that the developer picks them.
#
# Contract asked of the developer:
# - a string column on `users` named `theme_preference` or `theme`, NOT NULL,
#   default "system", with a CHECK constraint limiting it to system|light|dark;
# - the model refuses any other value (validation, or an enum that raises);
# - the profile page (`/profil`) carries a form editing it through a field named
#   user[theme_preference] or user[theme] (select or radio buttons). The form
#   action and verb are read from the page: the route is free as long as it is
#   an HTTP mutation, outside any account identifier, acting on current_user;
# - a signed-in page whose theme is "light" or "dark" renders
#   <html data-theme="light|dark">; with "system" the attribute is absent;
# - the TV page and the pages without a session never carry the attribute;
# - the preference is never part of a projection shown to other members.
module ThemePreferenceHelpers
  THEME_FIELD = /\[(theme_preference|theme)\]\z|\A(theme_preference|theme)\z/
  VALUES = %w[system light dark].freeze

  def theme_column = (User.column_names & %w[theme_preference theme]).first

  def themed_user(theme = "system", **attributes)
    user = create(:user, **attributes)
    raise "users has no theme preference column" unless theme_column

    user.update_columns(theme_column => theme) unless theme == "system"
    user
  end

  def stored_theme(user) = User.find(user.id).read_attribute(theme_column)

  def sign_in_as(user)
    post "/users/sign_in", params: { user: { email: user.email, password: user.password } }
  end

  def html_theme(body = response.body) = Nokogiri::HTML(body).at_css("html")&.[]("data-theme")

  # [form node, field node] of the theme field on the profile page.
  def theme_form_and_field
    get "/profil"
    Nokogiri::HTML(response.body).css("form").each do |form|
      field = form.css("[name]").find { |node| node["name"].to_s.match?(THEME_FIELD) }
      return [ form, field ] if field
    end
    nil
  end

  # Submits +value+ through the real form of the profile page; extra params are
  # merged into the form fields (forged parameters).
  def submit_theme(value, extra: {}, token: true)
    form, field = theme_form_and_field
    raise "the profile page has no theme form" unless form

    params = { field["name"] => value }.merge(extra)
    params["authenticity_token"] = form.at_css("input[name=authenticity_token]")&.[]("value") if token
    verb = (form.at_css("input[name=_method]")&.[]("value") || form["method"] || "post").downcase
    public_send(verb, form["action"].presence || "/profil", params: params)
  end

  def refused_by_model?(user, value)
    user.public_send(:"#{theme_column}=", value)
    !user.valid?
  rescue ArgumentError
    true
  end

  def refused_by_database?(user, value)
    User.transaction(requires_new: true) do
      User.where(id: user.id).update_all(theme_column => value)
    end
    false
  rescue ActiveRecord::StatementInvalid
    true
  end
end

# Helpers for the access panel specs (AuthVisual + tabbed access card).
#
# Contract asked of the developer (stated in the ticket comment):
# - the panel root carries `data-access-panel` and contains the AuthVisual
#   (`data-auth-visual`) and the card (`data-access-card`);
# - the card holds a `role="tablist"` of `role="tab"` elements (each with
#   `data-tab-key`, `aria-selected`) and one `role="tabpanel"` per tab;
# - inside the active tabpanel, the current step is an element carrying
#   `data-step` ("sign_in", "forgot_password" or "reset_password"); steps that
#   are not current, if present in the markup, carry the `hidden` attribute;
# - flash messages (notice / alert) are displayed inside the card, in an element
#   carrying `data-access-message`;
# - forms post to the Devise routes: sign in -> POST /users/sign_in, forgotten
#   password -> POST /users/password, new password -> PUT /users/password.
module AccessPanelHelpers
  PASSWORD = "correct horse battery staple".freeze

  def doc = Nokogiri::HTML(response.body)

  def hidden_node?(node)
    node.key?("hidden") || node.ancestors.any? { |ancestor| ancestor.element? && ancestor.key?("hidden") }
  end

  # Nodes matching +selector+ that are not hidden by the `hidden` attribute.
  def visible(selector) = doc.css(selector).reject { |node| hidden_node?(node) }

  def access_card = doc.at_css("[data-access-panel] [data-access-card]")

  def tab_keys = access_card.css("[role=tab]").map { |tab| tab["data-tab-key"] }

  def selected_tab_keys = access_card.css("[role=tab][aria-selected=true]").map { |tab| tab["data-tab-key"] }

  def visible_steps = visible("[data-access-card] [data-step]").map { |step| step["data-step"] }

  def visible_form_fields
    visible("[data-access-card] [data-step] input:not([type=hidden]):not([type=submit]):not([type=button])")
  end

  # Text of the flash messages displayed inside the card.
  def card_message = doc.css("[data-access-card] [data-access-message]").map { |node| node.text.squish }.join(" ")

  def locale_values(files = Rails.root.glob("config/locales/{fr,devise.fr}.yml"))
    files.flat_map { |file| strings_of(YAML.load_file(file)) }.uniq
  end

  def strings_of(node)
    node.is_a?(Hash) ? node.values.flat_map { |value| strings_of(value) } : [ node.to_s.strip ]
  end

  # Reset token of a fresh reset request for +user+ (raw token, as mailed).
  def reset_token_for(user) = user.send_reset_password_instructions

  # Follows one redirect when there is one.
  def follow_if_redirected
    follow_redirect! if response.redirect?
  end
end

RSpec.configure { |config| config.include AccessPanelHelpers, type: :access_panel }

# Helpers of the « Créer un compte » tab (see the ticket comment for the contract):
# - the tab has `data-tab-key="sign_up"`, its step is `data-step="sign_up"` and
#   holds the registration form (POST /users);
# - the readable-identifier preview is an element `[data-readable-id-preview]`
#   with an id, tied to the pseudo field by `aria-describedby`;
# - the pseudo field is the only text field of the step besides the e-mail.
module SignUpTabHelpers
  PASSWORD = "correct horse battery staple".freeze

  def sign_up_step = visible("[data-access-card] [data-step=sign_up]").first

  def sign_up_form
    sign_up_step&.at_css("form") ||
      raise(RSpec::Expectations::ExpectationNotMetError, "the « Créer un compte » step (data-step=sign_up) with its form is absent")
  end

  # Name (without the `user[...]` wrapper) of the pseudo field of the tab.
  def pseudo_field_name
    names = sign_up_form.css("input[name^='user[']").map { |input| input["name"][/user\[(\w+)\]/, 1] }
    (names - %w[email password password_confirmation]).first
  end

  def pseudo_input = sign_up_form.at_css("input[name='user[#{pseudo_field_name}]']")

  # Posts the sign-up form as the browser would: every named field of the form
  # (hidden ones included) with the given values.
  def submit_sign_up(pseudo:, email:, password: PASSWORD, password_confirmation: password)
    get "/users/sign_up"
    form = sign_up_form
    params = form.css("input[name], textarea[name]").to_h { |input| [ input["name"], input["value"].to_s ] }
    params["user[#{pseudo_field_name}]"] = pseudo
    params["user[email]"] = email
    params["user[password]"] = password
    params["user[password_confirmation]"] = password_confirmation if params.key?("user[password_confirmation]")
    post form["action"], params: params
  end
end

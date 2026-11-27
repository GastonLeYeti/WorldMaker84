# Devise's password endpoints only answer HTML by default (406 otherwise).
# Serving JSON too lets the non-disclosing answer of the paranoid mode be
# identical in both formats.
Rails.application.config.to_prepare do
  Devise::PasswordsController.respond_to :html, :json
end

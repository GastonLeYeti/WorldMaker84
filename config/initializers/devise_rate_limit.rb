# Applies the per-IP rate limit to the three public Devise entries (ADR-10).
Rails.application.config.to_prepare do
  [ Devise::SessionsController, Devise::RegistrationsController, Devise::PasswordsController ].each do |controller|
    controller.include DeviseRateLimited
  end
end

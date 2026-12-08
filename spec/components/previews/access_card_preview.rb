# Lookbook catalogue of the access panel components (/lookbook in development).
class AccessCardPreview < ViewComponent::Preview
  layout false

  # @label AuthVisual
  def auth_visual
    render AuthVisualComponent.new
  end

  # @label Carte d'accès : se connecter
  def sign_in
    render AccessCardComponent.new(step: :sign_in)
  end

  # @label Carte d'accès : mot de passe oublié
  def forgot_password
    render AccessCardComponent.new(step: :forgot_password)
  end

  # @label Carte d'accès : nouveau mot de passe
  def reset_password
    render AccessCardComponent.new(step: :reset_password, reset_password_token: "token", minimum_password_length: 6)
  end

  # @label Carte d'accès : message d'alerte
  def alert
    render AccessCardComponent.new(step: :sign_in, alert: I18n.t("devise.failure.invalid", authentication_keys: "Adresse e-mail"))
  end

  # @label Panneau d'accès complet
  def panel
    render AccessPanelComponent.new(step: :sign_in)
  end
end

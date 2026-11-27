module AccessCard
  # « Se connecter » step: e-mail, password (with its show/hide control and the
  # link to the « mot de passe oublié » step), remember me. Posts to the
  # Devise session route; the failure message is the same for an unknown
  # address and a wrong password and comes from the server.
  class SignInStepComponent < ViewComponent::Base
    def initialize(email: nil, current: true, autofocus: false, heading_level: 1)
      @email = email
      @current = current
      @autofocus = autofocus
      @heading_level = heading_level
      super()
    end
  end
end

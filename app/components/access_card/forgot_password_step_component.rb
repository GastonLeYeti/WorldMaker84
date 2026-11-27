module AccessCard
  # « Mot de passe oublié » step: one e-mail field. The confirmation shown after
  # the submission is the neutral flash of the server, displayed in the card
  # whether or not the address belongs to an account; nothing here echoes the
  # address back.
  class ForgotPasswordStepComponent < ViewComponent::Base
    def initialize(email: nil, errors: nil, current: true, autofocus: false, heading_level: 1, back_href: nil)
      @email = email
      @errors = errors
      @current = current
      @autofocus = autofocus
      @heading_level = heading_level
      @back_href = back_href
      super()
    end

    private

    # No-JavaScript target of the « back » control: the sign-in page unless the hosting page says otherwise.
    def back_href = @back_href || new_user_session_path

    def email_error = @errors&.full_messages_for(:email)&.first
  end
end

module AccessCard
  # « Nouveau mot de passe » step, reached from the link of the reset e-mail.
  # The reset token travels in a hidden field; an error is shown under its
  # field and linked to it (aria-describedby). No planche exists for this step:
  # it is built from the design system fields and the primary button.
  class ResetPasswordStepComponent < ViewComponent::Base
    def initialize(reset_password_token:, minimum_password_length: nil, errors: nil, current: true, autofocus: false, heading_level: 1)
      @reset_password_token = reset_password_token
      @minimum_password_length = minimum_password_length
      @errors = errors
      @current = current
      @autofocus = autofocus
      @heading_level = heading_level
      super()
    end

    private

    def hint
      return unless @minimum_password_length

      t("devise.passwords.edit.minimum_password_length", count: @minimum_password_length)
    end

    def error_on(attribute) = @errors&.full_messages_for(attribute)&.to_sentence.presence
  end
end

module AccessCard
  # « Créer un compte » step: pseudo, e-mail, password, and the preview of the
  # readable identifier the account will receive (#GAN-???? for « Gaston »),
  # announced as final. Posts to the Devise registration route.
  #
  # The preview is display only. It is computed in the browser while the pseudo
  # is typed (readable-id-preview Stimulus controller, no request) and never
  # submitted: the identifier is attributed by the server. The four digits are
  # never shown. Without JavaScript, the preview shows what the server can say
  # from the pseudo that was kept after a refusal.
  class SignUpStepComponent < ViewComponent::Base
    PREVIEW_ID = "sign_up_readable_id_preview".freeze

    def initialize(pseudo: nil, email: nil, errors: nil, minimum_password_length: nil, current: true,
                   autofocus: false, heading_level: 1)
      @pseudo = pseudo
      @email = email
      @errors = errors
      @minimum_password_length = minimum_password_length
      @current = current
      @autofocus = autofocus
      @heading_level = heading_level
      super()
    end

    private

    def preview_id = PREVIEW_ID

    def placeholder = t("access_card.sign_up.preview_placeholder")

    # Same rule as the server (ReadableId), letters only, digits masked.
    def initial_preview
      return placeholder if @pseudo.blank?

      "##{ReadableId.prefix(@pseudo)}-#{'?' * ReadableId::DIGITS}"
    end

    def password_hint
      return unless @minimum_password_length

      t("devise.registrations.new.minimum_password_length", count: @minimum_password_length)
    end

    def error_on(attribute) = @errors&.full_messages_for(attribute)&.to_sentence.presence
  end
end

# Devise mailer sending every message from the service address only: no
# Reply-To header, so a reply never reaches a person.
class DeviseMailer < Devise::Mailer
  # Devise::Mailer does not inherit ApplicationMailer: apply the shared
  # parchment layout (HTML and text) explicitly.
  layout "mailer"

  protected

  # Devise defaults the Reply-To to the sender; remove it.
  def headers_for(action, opts)
    super.except(:reply_to)
  end
end

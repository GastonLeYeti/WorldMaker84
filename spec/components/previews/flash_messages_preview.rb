# Lookbook catalogue of the flash messages of the common layout.
class FlashMessagesPreview < ViewComponent::Preview
  # @label Information
  def notice
    render FlashMessagesComponent.new(notice: "Vous êtes déjà connecté(e).")
  end

  # @label Alerte
  def alert
    render FlashMessagesComponent.new(alert: "Une erreur est survenue.")
  end
end

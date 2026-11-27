# Lookbook catalogue of the common header of the pages outside a party.
class CommonHeaderPreview < ViewComponent::Preview
  # @label En-tête d'un utilisateur connecté
  def signed_in
    render CommonHeaderComponent.new(user: Struct.new(:readable_id).new("#GAN-1234"), active: :tables)
  end
end

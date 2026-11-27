# Lookbook catalogue of the generated avatar (initials of the pseudo).
class AvatarPreview < ViewComponent::Preview
  # @label Avatar de profil
  def profile
    render AvatarComponent.new(pseudo: "Gaston", size: :lg)
  end

  # @label Avatar d'un pseudo composé
  def compound_pseudo
    render AvatarComponent.new(pseudo: "Mira Bel", size: :lg)
  end
end

# Lookbook catalogue of the foundations of the component library (/lookbook in
# development). Every preview shows all the states of a component in both
# themes, side by side (the templates of foundations/ repeat their body once
# per colour scheme). Records are built in memory, never saved.
class FoundationsPreview < ViewComponent::Preview
  # @label Badge secret
  def secret_badge
    render_with_template(template: "foundations/secret_badge")
  end

  # @label Badge de rareté (cinq niveaux)
  def rarity_badge
    render_with_template(template: "foundations/rarity_badge")
  end

  # @label Teintes d'onglet (barre de partie, onglet courant, Combat désactivé)
  def tab_hues
    render_with_template(template: "foundations/tab_hues", locals: { party: sample_party })
  end

  # @label Chips et badges de statut (vocabulaire de tons commun)
  def tones
    render_with_template(template: "foundations/tones")
  end

  # @label Pions (formes et états)
  def pawns
    render_with_template(template: "foundations/pawns")
  end

  # @label Tuiles de choix (ligne, carte, vignette)
  def choice_tiles
    render_with_template(template: "foundations/choice_tiles", locals: { race: sample_race })
  end

  # @label Confirmation (annuler, supprimer, fermer)
  def confirm_popups
    render_with_template(template: "foundations/confirm_popups", locals: { party: sample_party })
  end

  # @label Icônes
  def icons
    render_with_template(template: "foundations/icons")
  end

  # @label Ligne de liste
  def list_rows
    render_with_template(template: "foundations/list_rows")
  end

  # @label Chip de modificateur
  def modifier_chips
    render_with_template(template: "foundations/modifier_chips")
  end

  # @label Popup
  def popup
    render_with_template(template: "foundations/popup")
  end

  # @label Vignettes des six mondes
  def vignettes
    render_with_template(template: "foundations/vignettes")
  end

  private

  def sample_party
    Party.instantiate("id" => 7, "name" => "Les Brumes d'Ys", "status" => "ready")
  end

  def sample_race
    Race.new(id: 1, name: "Elfe", own_skill: "Vision nocturne", dexterity_modifier: 2, strength_modifier: -1)
  end
end

# Lookbook catalogue of the design system base components (/lookbook in
# development). Labels come from config/locales/fr.yml like on any screen.
class DesignSystemPreview < ViewComponent::Preview
  # @label Bouton primaire
  def primary_button
    render ButtonComponent.new(variant: :primary).with_content(t("buttons.primary"))
  end

  # @label Bouton secondaire
  def secondary_button
    render ButtonComponent.new(variant: :secondary).with_content(t("buttons.secondary"))
  end

  # @label Bouton tertiaire
  def tertiary_button
    render ButtonComponent.new(variant: :tertiary).with_content(t("buttons.tertiary"))
  end

  # @label Bouton danger
  def danger_button
    render ButtonComponent.new(variant: :danger).with_content(t("buttons.danger"))
  end

  # @label Bouton désactivé
  def disabled_button
    render ButtonComponent.new(disabled: true).with_content(t("buttons.disabled"))
  end

  # @label Bouton icône seule
  def icon_button
    render IconButtonComponent.new(label: t("buttons.icon_add"), icon: :plus)
  end

  # @label Carte sélectionnée
  def selected_card
    render CardComponent.new(selected: true).with_content(t("cards.selected_body"))
  end

  # @label Champ avec libellé
  def field
    render FieldComponent.new(name: "email", type: "email", label: t("fields.email"), hint: t("fields.email_hint"))
  end

  # @label Interrupteur
  def switch
    render SwitchComponent.new(name: "reminders", label: t("fields.switch_on"), checked: true)
  end

  # @label Segmented à deux segments
  def segmented
    render SegmentedComponent.new(label: t("segmented.group"), selected: "cards",
                                  options: [ [ "cards", t("segmented.cards") ], [ "list", t("segmented.list") ] ])
  end

  # @label Segmented à trois segments
  def segmented_three
    render SegmentedComponent.new(label: t("segmented.group_three"), selected: "list",
                                  options: [ [ "cards", t("segmented.cards") ], [ "list", t("segmented.list") ],
                                             [ "map", t("segmented.map") ] ])
  end

  # @label Segmented dans un formulaire (field:)
  def segmented_in_form
    render_with_template
  end

  # @label Chip
  def chip
    render ChipComponent.new(tone: :accent).with_content(t("chips.bonus"))
  end

  # @label Badge de statut
  def status_badge
    render StatusBadgeComponent.new(tone: :success).with_content(t("chips.status_ready"))
  end

  private

  def t(key)
    I18n.t("design_system.show.#{key}")
  end
end

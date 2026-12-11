# Secret badge: what only the game master sees (a hidden creature, an
# unrevealed NPC, a note of the guide). Moon blue (--c-secret), always dashed,
# with a crossed-out eye, a word and a complete accessible name ("Secret,
# visible du MJ seulement"; the visible word opens it, WCAG 2.5.3).
#
# Why a component of its own rather than a StatusBadge tone: the secret is
# neither a state nor a category, it is a visibility rule. It must never lose
# its dashed outline nor its pictogram (the colour alone would not carry it),
# and it has no meaning outside the game master view. The server decides
# whether it is rendered at all: a player's page never contains it.
class SecretBadgeComponent < ViewComponent::Base
  # +label+: the visible word, "Secret" when omitted.
  def initialize(label: nil)
    @label = label
    super()
  end

  def call
    tag.span(class: "ds-secret-badge") do
      safe_join([ render(IconComponent.new(name: :eye_off)),
                  tag.span(@label || t("secret_badge.label")),
                  tag.span(", #{t('secret_badge.audience')}", class: "ds-visually-hidden") ])
    end
  end
end

# Text button in one of the four design system variants. Renders a link when
# `href` is given (navigation), a real <button> otherwise (action).
class ButtonComponent < ViewComponent::Base
  VARIANTS = %i[primary secondary tertiary danger].freeze

  def initialize(variant: :primary, href: nil, type: "button", disabled: false, hero: false, **html_options)
    raise ArgumentError, "unknown variant #{variant.inspect}" unless VARIANTS.include?(variant)

    @variant = variant
    @href = href
    @type = type
    @disabled = disabled
    @hero = hero
    @html_options = html_options
    super()
  end

  def call
    return link_to(content, @href, class: classes, **@html_options) if @href && !@disabled

    tag.button(content, type: @type, disabled: @disabled, class: classes, **@html_options)
  end

  private

  def classes
    class_names("ds-button", "ds-button--#{@variant}", "ds-button--hero": @hero)
  end
end

# The access panel: AuthVisual on the left, access card on the right. It is
# what the Devise routes render (sign in, forgotten password, new password)
# and what the landing hosts; it never redefines the card, it composes it.
class AccessPanelComponent < ViewComponent::Base
  # Accepts every option of AccessCardComponent.
  def initialize(step:, tabs: AccessCardComponent::TABS, **card_options)
    @step = step.to_sym
    @tabs = tabs
    @card_options = card_options
    super()
  end

  private

  def visual
    AuthVisualComponent.new(headline: t("access_panel.#{@step}.headline"), sub: t("access_panel.#{@step}.sub"))
  end

  def card = AccessCardComponent.new(step: @step, tabs: @tabs, **@card_options)
end

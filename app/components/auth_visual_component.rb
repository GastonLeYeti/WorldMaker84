# Decorative visual of the access panel: a stylised game map (flat terrain,
# 48 px grid, walls, fog, vision circle, pawns) with its HUD and a tagline. It
# carries no account data and is hidden from assistive technology: the access
# card holds the page meaning. Colours come from the tokens only (auth_visual
# classes in screens_access.css).
class AuthVisualComponent < ViewComponent::Base
  # Pawns of the illustration: initial, centre x / y in the 760 x 588 map, tone, kind of PawnComponent.
  PAWNS = [
    { initial: "N", x: 296, y: 304, tone: :ally, kind: :player },
    { initial: "K", x: 348, y: 352, tone: :ally, kind: :player },
    { initial: "O", x: 256, y: 364, tone: :ally, kind: :player },
    { initial: "M", x: 456, y: 168, tone: :foe, kind: :hostile }
  ].freeze

  def initialize(headline: nil, sub: nil)
    @headline = headline
    @sub = sub
    super()
  end

  def headline = @headline || t("auth_visual.headline")

  def sub = @sub || t("auth_visual.sub")
end

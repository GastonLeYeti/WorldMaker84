# Carousel of the sheets of the table: one VitalsCard per slide, scrolled by
# the previous / next buttons or by the keyboard (the region is focusable).
# The sheet-carousel Stimulus controller only scrolls; without JavaScript the
# strip scrolls natively.
class SheetCarouselComponent < ViewComponent::Base
  def initialize(summaries:, scope: nil)
    @summaries = summaries
    @scope = scope
    super()
  end

  attr_reader :summaries, :scope
end

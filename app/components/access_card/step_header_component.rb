module AccessCard
  # Eyebrow, title and introduction of one step of the access card.
  class StepHeaderComponent < ViewComponent::Base
    # heading_level: 1 on a page of its own (the Devise routes), 2 when the card
    # is hosted by a page that already has its h1 (the landing).
    def initialize(step:, heading_level: 1)
      @step = step
      @heading_level = heading_level
      super()
    end

    private

    def heading_tag = :"h#{@heading_level}"

    def text(key) = t("access_card.#{@step}.#{key}")
  end
end

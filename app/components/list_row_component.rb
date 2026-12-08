# List row (44-56 px, separator drawn as an inset shadow, no background).
# Meant to be rendered inside a <ul class="ds-list">.
class ListRowComponent < ViewComponent::Base
  renders_one :trailing

  def initialize(title:, detail: nil)
    @title = title
    @detail = detail
    super()
  end

  def call
    tag.li(class: "ds-list-row") do
      safe_join([ text_block, trailing ].compact)
    end
  end

  private

  def text_block
    tag.div do
      safe_join([ tag.div(@title, class: "ds-list-row__title"),
                  (tag.div(@detail, class: "ds-list-row__detail ds-tabular") if @detail) ].compact)
    end
  end
end

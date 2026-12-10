# Card / panel. The selected state is an inset accent ring, never a shadow.
# `class` and `data` given by the caller are added to the card's own, never
# replace them.
class CardComponent < ViewComponent::Base
  def initialize(selected: false, tag_name: :section, data: {}, **html_options)
    @selected = selected
    @tag_name = tag_name
    @data = data
    @extra_class = html_options.delete(:class)
    @html_options = html_options
    super()
  end

  def call
    content_tag(@tag_name, content, class: class_names("ds-card", @extra_class, "ds-card--selected": @selected),
                data: { selected: @selected.presence }.merge(@data), **@html_options)
  end
end

# Popup: a native modal <dialog> (focus trap, Escape and inert page come from
# the browser), named by its title. It stays closed until a button opens it
# (dialog Stimulus controller). The only surface of the application with a
# shadow. The caller supplies the body; `title_id` is unique on the page.
class PopupComponent < ViewComponent::Base
  def initialize(title:, title_id:, **html_options)
    @title = title
    @title_id = title_id
    @html_options = html_options
    super()
  end

  def call
    data = { dialog_target: "dialog" }.merge(@html_options.delete(:data) || {})
    tag.dialog(class: "ds-popup", aria: { labelledby: @title_id, modal: true }, data: data, **@html_options) do
      safe_join([ tag.h2(@title, id: @title_id, class: "ds-popup__title"), content ])
    end
  end
end

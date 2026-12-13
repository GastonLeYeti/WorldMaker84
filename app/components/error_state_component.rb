# Error state: a message and a « Réessayer » action, announced at once
# (role="alert"). The retry is a real button (or a link when +retry_url+ is
# given); the screen decides what retrying does.
class ErrorStateComponent < ViewComponent::Base
  def initialize(title: nil, message: nil, retry_url: nil)
    @title = title || I18n.t("library_sheet.state.error_title")
    @message = message || I18n.t("library_sheet.state.error_hint")
    @retry_url = retry_url
    super()
  end

  def call
    tag.div(class: "ds-state ds-state--error ds-card", role: "alert") do
      safe_join([ tag.p(@title, class: "ds-state__title"),
                  tag.p(@message, class: "ds-state__hint"),
                  tag.div(retry_control, class: "ds-state__action") ])
    end
  end

  private

  def retry_control
    render(ButtonComponent.new(variant: :secondary, href: @retry_url)) { I18n.t("library_sheet.state.retry") }
  end
end

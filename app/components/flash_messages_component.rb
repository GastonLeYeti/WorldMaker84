# Flash messages of the common layout: a notice is announced politely
# (role="status"), an alert assertively (role="alert"). Presentation only; the
# text comes from the server. A page that owns a <main> renders the component
# inside it and says so with content_for(:flash_in_main); otherwise the layout
# renders it above the page. The access card shows its own messages.
class FlashMessagesComponent < ViewComponent::Base
  def initialize(notice: nil, alert: nil)
    @notice = notice
    @alert = alert
    super()
  end

  def render? = @notice.present? || @alert.present?
end

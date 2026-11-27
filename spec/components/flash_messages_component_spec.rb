require "rails_helper"

RSpec.describe FlashMessagesComponent, type: :component do
  it "announces a notice as a status and an alert as an alert" do
    html = render_inline(described_class.new(notice: "Info", alert: "Oups"))

    expect(html.css("div.flash.flash-notice[role=status]").text).to include("Info")
    expect(html.css("div.flash.flash-alert[role=alert]").text).to include("Oups")
  end

  it "renders nothing without a message" do
    expect(render_inline(described_class.new).to_html).to be_blank
  end
end

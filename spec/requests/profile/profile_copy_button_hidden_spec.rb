require "rails_helper"

# The copy button is rendered `hidden` and revealed by JavaScript only when the
# clipboard API exists. A display rule on .ds-button must not defeat `hidden`,
# otherwise a dead button shows without JavaScript.
RSpec.describe "Profile copy button visibility", type: :request do
  include ProfileHelpers

  let(:stylesheet) { Rails.root.join("app/assets/stylesheets/screens_profile.css").read }

  before do
    sign_in_account(create_account(pseudo: "Gaston", email: "gaston@example.test"))
    get profile_path
  end

  it "renders the copy button with the hidden attribute" do
    button = Nokogiri::HTML(response.body).at_css("[data-clipboard-target='button']")

    expect(button).to be_present
    expect(button).to have_attribute("hidden")
  end

  it "keeps the hidden copy button out of the layout" do
    expect(stylesheet).to match(/\.profile\s+\.ds-button\[hidden\]\s*\{\s*display:\s*none;?\s*\}/)
  end
end

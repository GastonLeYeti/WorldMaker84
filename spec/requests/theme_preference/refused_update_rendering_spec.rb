require "rails_helper"

# A refused update never leaks the submitted value into <html data-theme>: the
# page shows the stored choice.
RSpec.describe "Theme preference after a refused update", type: :request do
  include ThemePreferenceHelpers

  let!(:account) { themed_user("light") }

  before { sign_in_as(account) }

  it "shows the stored theme, not the refused value" do
    submit_theme("<script>x")
    expect(response.status).to eq(422)
    expect(html_theme).to eq("light")
  end

  it "has no attribute after a refused value when the stored theme is system" do
    account.update_columns(theme_column => "system")
    submit_theme("sepia")
    expect(Nokogiri::HTML(response.body).at_css("html").key?("data-theme")).to be(false)
  end

  it "shows the stored theme when the pseudo is invalid and dark is submitted" do
    submit_theme("dark", extra: { "user[pseudo]" => "" })
    expect(response.status).to eq(422)
    expect(html_theme).to eq("light")
    expect(stored_theme(account)).to eq("light")
  end
end

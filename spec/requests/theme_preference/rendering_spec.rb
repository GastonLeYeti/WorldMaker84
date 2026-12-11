require "rails_helper"

# Acceptance (account theme preference): <html data-theme> follows the stored
# choice of a signed-in account; system leaves it absent; the TV page and the
# pages without a session depend on no account preference.
RSpec.describe "Theme preference rendering", type: :request do
  include ThemePreferenceHelpers
  include AccountsHelpers
  include TvLinkHelpers

  def signed_in_pages = [ DashboardController::PATH, "/profil" ]

  %w[light dark].each do |theme|
    it "carries data-theme=#{theme} on every signed-in page of an account that chose it" do
      sign_in_as(themed_user(theme))
      signed_in_pages.each do |path|
        get path
        expect(response).to have_http_status(:ok)
        expect(html_theme).to eq(theme), "#{path} rendered #{html_theme.inspect}"
      end
    end
  end

  it "has no data-theme attribute with the system preference (follows prefers-color-scheme)" do
    sign_in_as(themed_user("system"))
    signed_in_pages.each do |path|
      get path
      expect(Nokogiri::HTML(response.body).at_css("html").key?("data-theme")).to be(false)
    end
  end

  it "applies the new choice on the next page after the update" do
    sign_in_as(themed_user("system"))
    submit_theme("dark")
    get "/profil"
    expect(html_theme).to eq("dark")
  end

  it "does not carry one account's theme to another account's pages" do
    themed_user("dark")
    sign_in_as(themed_user("system"))
    get "/profil"
    expect(Nokogiri::HTML(response.body).at_css("html").key?("data-theme")).to be(false)
  end

  it "has no data-theme on the sign-in and sign-up pages" do
    %w[/users/sign_in /users/sign_up].each do |path|
      get path
      expect(response).to have_http_status(:ok)
      expect(Nokogiri::HTML(response.body).at_css("html").key?("data-theme")).to be(false)
    end
  end

  it "has no data-theme on the sign-in page right after a dark account signed out" do
    sign_in_as(themed_user("dark"))
    delete "/users/sign_out"
    get "/users/sign_in"
    expect(Nokogiri::HTML(response.body).at_css("html").key?("data-theme")).to be(false)
  end

  it "has no data-theme on the TV page, even in the session of a dark account" do
    gm = themed_user("dark")
    party = create(:party)
    create(:party_membership, :game_master, party: party, user: gm)
    session = open_session
    login(session, gm)
    link = JSON.parse(api(session, :post, link_path(party)).body)
    session.get url_path(link["url"])
    expect(session.response).to have_http_status(:ok)
    expect(Nokogiri::HTML(session.response.body).at_css("html").key?("data-theme")).to be(false)
  end

  it "has a TV layout that does not read the preference" do
    source = Rails.root.join("app/views/layouts/tv_screen.html.erb").read
    expect(source).not_to match(/theme/i)
  end
end

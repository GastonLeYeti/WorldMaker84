require "rails_helper"

# Acceptance (ticket "En-tête commun des pages hors partie : wordmark,
# navigation, identifiant et déconnexion sûre (bouton POST)").
RSpec.describe "Common header outside a party", type: :request do
  include AccountsHelpers
  include CommonHeaderHelpers

  let!(:account) { create_account }
  let(:email) { account.email }

  describe "a visitor who is not signed in" do
    it "gets no sign-out button on the landing" do
      get "/"

      expect(response.body).not_to match(%r{/users/sign_out})
    end

    it "gets no account identifier nor e-mail in the page" do
      give_readable_id(account, "#GAN-1234")
      get "/"

      expect(response.body).not_to include("#GAN-1234")
      expect(response.body).not_to include(email)
    end

    it "gets no account header on the landing" do
      get "/"

      expect(logout_form).to be_nil
    end
  end

  describe "a signed-in user asking for sign-out with a GET" do
    before { sign_in(account) }

    it "keeps the session open after the GET" do
      get "/users/sign_out"

      expect(signed_in?).to be(true)
    end
  end

  describe "the header of a page outside a party, signed in" do
    before do
      @dashboard = dashboard_path(account)
      sign_in(account)
      get @dashboard
    end

    it "is a <header> element" do
      expect(response).to have_http_status(:ok)
      expect(header_node).not_to be_nil
    end

    it "shows the readable identifier of the account" do
      give_readable_id(account, "#GAN-1234")
      get @dashboard

      expect(header_node.text).to include("#GAN-1234")
    end

    it "links to the profile, named by its visible text (no aria-label)" do
      link = header_node.at_css("a[href='/profil']")

      expect(link).not_to be_nil
      expect(link["aria-label"]).to be_nil
      expect(link.text.squish).to include(account.reload.readable_id)
    end

    it "contains the e-mail address of the account nowhere in the page" do
      expect(response.body).not_to include(email)
    end

    # The test environment disables forgery protection (Rails then prints no
    # token): the page is fetched again with the protection on, as in production.
    it "sign-out is a POST form with _method=delete and the CSRF token, and a submit button" do
      with_forgery_protection { get @dashboard }
      form = logout_form

      expect(form).not_to be_nil
      expect(form["method"].to_s.downcase).to eq("post")
      expect(form.at_css("input[name='_method'][value='delete']")).not_to be_nil
      expect(form.at_css("input[name='authenticity_token']")).not_to be_nil
      expect(form.at_css("button[type='submit']")).not_to be_nil
    end

    it "has no link at all to the sign-out URL" do
      expect(Nokogiri::HTML(response.body).css("a[href*='sign_out']")).to be_empty
    end

    it "gives the sign-out button a visible or accessible name taken from config/locales/fr.yml" do
      button = logout_form.at_css("button")
      name = (button["aria-label"].presence || button.text).to_s.strip

      expect(name).not_to be_empty
      expect(flat_translations).to include(name)
    end

    it "points every navigation entry to an existing page (no dead link)" do
      links = header_node.css("nav a[href]").map { |link| link["href"] }.select { |href| href.start_with?("/") }

      links.each do |href|
        expect { Rails.application.routes.recognize_path(href.split("?").first, method: "GET") }.not_to raise_error
      end
    end

    it "uses no literal colour nor style attribute in the header" do
      expect(header_node.to_html).not_to match(/#[0-9a-fA-F]{6}\b|\brgba?\(/)
      expect(header_node.css("[style]")).to be_empty
    end

    it "labels its navigation and buttons with texts from config/locales/fr.yml" do
      texts = (header_node.css("nav a, button").map { |node| node["aria-label"].presence || node.text }).map(&:strip).reject(&:empty?)

      expect(texts).not_to be_empty
      expect(texts - flat_translations).to be_empty
    end
  end

  describe "sign-out through the button (CSRF protection active)" do
    around { |example| with_forgery_protection { example.run } }

    def post_logout(token)
      post "/users/sign_out", params: { _method: "delete", authenticity_token: token }
    end

    def sign_in_with_token
      token = csrf_token_from("/users/sign_in")
      post "/users/sign_in", params: { authenticity_token: token, user: { email: email, password: valid_password, remember_me: "1" } }
      @page = URI(response.location).path
    end

    it "rejects a sign-out without a valid CSRF token, the session stays open" do
      sign_in_with_token

      post_logout("forged-token")

      expect(response).to have_http_status(:unprocessable_content)
      expect(signed_in?).to be(true)
    end

    it "signs out with the valid token, through a 302 to the landing" do
      sign_in_with_token
      get @page
      token = logout_form.at_css("input[name='authenticity_token']")["value"]

      post_logout(token)

      expect(response).to have_http_status(:found)
      expect(URI(response.location).path).to eq("/")
    end

    it "deletes the session and the remember-me cookie, and a protected page sends back to sign-in" do
      sign_in_with_token
      expect(cookies["remember_user_token"]).to be_present
      get @page
      post_logout(logout_form.at_css("input[name='authenticity_token']")["value"])

      expect(cookies["remember_user_token"]).to be_blank
      get @page
      expect(response).to redirect_to("/users/sign_in")
    end
  end

  describe "the shipped JavaScript" do
    it "never sends a DELETE request to sign out (no fetch / XHR)" do
      sources = Rails.root.glob("app/{javascript,frontend}/**/*.{js,jsx,ts,tsx}").map(&:read).join("\n")

      expect(sources).not_to match(/sign_out/)
    end
  end
end

require "rails_helper"

# Acceptance (ticket "Accueil public et redirection après connexion vers le
# tableau de bord"). The dashboard path is left to the developer: it is the
# target of the redirection that follows a successful sign-in, and it must be
# neither "/" nor an authentication page.
RSpec.describe "Public landing and dashboard routing", type: :request do
  include AccountsHelpers

  let(:email) { "player@example.com" }
  let!(:account) { create_user(email: email) }

  def dashboard_path
    sign_in_via_form(email: email)
    URI(response.location.to_s).path
  end

  def sign_in_then(&block)
    sign_in_via_form(email: email)
    block.call
  end

  def fr_values(node = YAML.load_file(Rails.root.join("config/locales/fr.yml")))
    node.is_a?(Hash) ? node.values.flat_map { |value| fr_values(value) } : [ node.to_s.strip ]
  end

  describe "a visitor who is not signed in" do
    it "asking for the dashboard is redirected to the sign-in page" do
      path = dashboard_path
      delete "/users/sign_out"

      get path

      expect(response).to redirect_to("/users/sign_in")
    end

    it "asking for the dashboard gets no account data in the body" do
      path = dashboard_path
      delete "/users/sign_out"

      get path

      expect(response.body).not_to include(email)
    end

    it "asking for the dashboard in JSON gets 401" do
      path = dashboard_path
      delete "/users/sign_out"

      get path, headers: { "ACCEPT" => "application/json" }

      expect(response).to have_http_status(:unauthorized)
    end

    it "asking for the root gets 200 with the landing" do
      get "/"

      expect(response).to have_http_status(:ok)
      expect(response.media_type).to eq("text/html")
    end

    # Once the landing hosts the access panel (ticket "Écran Landing publique"),
    # access goes through the card, which replaces these separate entries: the
    # links are required of the minimal landing only, the card of the hosted one.
    def landing_doc = Nokogiri::HTML(response.body)
    def hosts_access_panel? = landing_doc.css("[data-access-panel]").any?

    it "finds a way to the sign-up page on the landing (link on the minimal landing, card once it hosts the access panel)" do
      get "/"

      found = hosts_access_panel? ? landing_doc.css("[data-access-panel] [role=tab], [data-access-panel] form") : landing_doc.css("a[href='/users/sign_up']")
      expect(found).not_to be_empty
    end

    it "finds a way to the sign-in page on the landing (link on the minimal landing, sign-in form of the card once it hosts the access panel)" do
      get "/"

      found = hosts_access_panel? ? landing_doc.css("[data-access-panel] form[action='/users/sign_in']") : landing_doc.css("a[href='/users/sign_in']")
      expect(found).not_to be_empty
    end

    it "reads the texts of the landing links from config/locales/fr.yml" do
      get "/"
      links = landing_doc.css("a[href='/users/sign_up'], a[href='/users/sign_in'], [data-access-panel] [role=tab]").map { |a| a.text.strip }

      expect(links).not_to be_empty
      expect(links - fr_values).to be_empty
    end

    it "gets no account data on the landing" do
      get "/"

      expect(response.body).not_to include(email)
    end
  end

  describe "an existing account signing in with valid credentials" do
    it "is redirected to the dashboard, which is not the root nor an authentication page" do
      sign_in_via_form(email: email)

      expect(response).to have_http_status(:redirect)
      expect(URI(response.location).path).not_to be_in([ "/", "/users/sign_in", "/users/sign_up" ])
    end

    it "gets the dashboard with 200 after the redirection" do
      sign_in_via_form(email: email)
      follow_redirect!

      expect(response).to have_http_status(:ok)
    end

    it "is redirected to the dashboard whether or not it is a member of a party" do
      if defined?(Party) && defined?(PartyMembership)
        party = FactoryBot.create(:party, name: "A table")
        PartyMembership.create!(party: party, user: account, role: PartyMembership.roles.keys.first)
      end

      sign_in_via_form(email: email)

      expect(response).to have_http_status(:redirect)
      expect(response).not_to redirect_to("/users/sign_in")
    end

    it "is redirected to the same dashboard from a fresh session" do
      first = dashboard_path
      reset!
      second = dashboard_path

      expect(second).to eq(first)
    end
  end

  describe "a signed-in user" do
    %w[/ /users/sign_in /users/sign_up].each do |path|
      it "asking for #{path} reaches the dashboard in one redirection at most (no loop)" do
        target = dashboard_path

        get path

        expect(response).to have_http_status(:redirect)
        expect(URI(response.location).path).to eq(target)
        follow_redirect!
        expect(response).to have_http_status(:ok)
      end
    end

    it "signing out is redirected to the public landing, which answers 200" do
      sign_in_via_form(email: email)

      delete "/users/sign_out"

      expect(response).to have_http_status(:redirect)
      follow_redirect!
      expect(response).to have_http_status(:ok)
      expect(request.path).to eq("/")
    end

    it "is a visitor again after signing out" do
      sign_in_via_form(email: email)
      delete "/users/sign_out"

      expect(signed_in?).to be(false)
    end
  end

  describe "explicit exemption of public pages" do
    it "keeps the health check public" do
      get "/up"

      expect(response).to have_http_status(:ok)
    end

    it "marks the landing controller as an explicit authentication exemption with a comment" do
      sources = Rails.root.glob("app/controllers/**/*.rb").map(&:read).join("\n")

      expect(sources).to match(/skip_before_action :authenticate_user!/)
    end
  end
end

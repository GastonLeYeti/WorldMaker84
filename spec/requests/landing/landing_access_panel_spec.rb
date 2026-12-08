require "rails_helper"

# Acceptance (ticket "Écran Landing publique : présentation du produit et
# hébergement du panneau d'accès"). The landing HOSTS the access panel
# delivered by the ticket "Carte d'accès" (markup contract: see
# spec/support/access_panel_helpers.rb); it never redefines it. The root route
# and the minimal landing page come from the ticket "Accueil public et
# redirection" (prerequisite).
RSpec.describe "Public landing hosting the access panel", type: :request do
  include AccountsHelpers
  include AccessPanelHelpers

  let(:email) { "player@example.com" }
  let!(:account) { create_user(email: email) }
  let!(:other_account) { create_user(email: "someone-else@example.com") }
  let!(:party) { FactoryBot.create(:party, name: "La Table Secrète") }

  describe "a visitor who is not signed in" do
    before { get "/" }

    it "gets 200 with an HTML landing" do
      expect(response).to have_http_status(:ok)
      expect(response.media_type).to eq("text/html")
    end

    it "contains no account data nor party data (e-mail, readable identifier, table name)" do
      expect(response.body).not_to include(email)
      expect(response.body).not_to include("someone-else@example.com")
      expect(response.body).not_to include(party.name)
      expect(response.body).not_to match(/#[A-Z]{3}-[0-9]{4}/)
    end

    it "hosts the access panel (AuthVisual + card) inside the main landmark" do
      expect(doc.css("main [data-access-panel] [data-auth-visual]")).not_to be_empty
      expect(doc.css("main [data-access-panel] [data-access-card]").size).to eq(1)
    end

    it "shows the « Se connecter » tab selected by default, its step sign_in visible" do
      expect(selected_tab_keys).to eq([ "sign_in" ])
      expect(visible_steps).to eq([ "sign_in" ])
    end

    it "lists the tabs of AccessCardComponent::TABS, no more and no fewer" do
      expect(tab_keys).to eq(AccessCardComponent::TABS.map { |tab| tab.key.to_s })
    end

    it "posts the card sign-in form to the existing Devise action" do
      form = visible("[data-access-card] [data-step=sign_in] form").first

      expect(form["action"]).to eq("/users/sign_in")
      expect(form["method"].to_s.downcase).to eq("post")
      expect(form.css("input[name='user[email]']")).not_to be_empty
      expect(form.css("input[name='user[password]']")).not_to be_empty
    end

    # The test environment disables forgery protection (Rails then prints no
    # token): the token is checked with the protection on, as in production.
    context "with CSRF protection enabled" do
      around { |example| with_forgery_protection { example.run } }

      it "carries a CSRF token in the card sign-in form" do
        get "/"
        form = visible("[data-access-card] [data-step=sign_in] form").first

        expect(form.css("input[name=authenticity_token]")).not_to be_empty
      end
    end

    it "has no link to a separate sign-in or sign-up page outside the card, nor in the card besides its tabs" do
      outside = doc.css("a[href]").reject { |link| link.ancestors.any? { |node| node.key?("data-access-card") } }
      inside = doc.css("[data-access-card] a[href]").reject { |link| link["role"] == "tab" }

      (outside + inside).each do |link|
        expect(link["href"]).not_to match(%r{/users/(sign_in|sign_up)})
      end
    end

    it "lets a visitor who signs in through the card reach the dashboard (redirect away from the landing and the authentication pages)" do
      sign_in_via_form(email: email)

      expect(response).to be_redirect
      expect(URI(response.location).path).not_to be_in([ "/", "/users/sign_in", "/users/sign_up" ])
    end
  end

  describe "accessible structure of the landing" do
    before { get "/" }

    it "has exactly one h1 and one main landmark" do
      expect(doc.css("h1").size).to eq(1)
      expect(doc.css("main").size).to eq(1)
    end

    it "has at most one header and one footer landmark" do
      expect(doc.css("header").size).to be <= 1
      expect(doc.css("footer").size).to be <= 1
    end

    it "exposes the tabs of the card with role tablist / tab and aria-selected on the active tab only" do
      expect(access_card.css("[role=tablist]").size).to eq(1)
      tabs = access_card.css("[role=tab]")
      expect(tabs).not_to be_empty
      expect(tabs.count { |tab| tab["aria-selected"] == "true" }).to eq(1)
      expect(tabs.map { |tab| tab["aria-selected"] }).to all(be_in(%w[true false]))
    end

    it "gives every field of the card an associated label" do
      fields = visible_form_fields

      expect(fields).not_to be_empty
      fields.each do |field|
        expect(field["id"]).to be_present
        expect(doc.css("label[for='#{field['id']}']")).not_to be_empty
      end
    end
  end

  describe "design system and locale usage" do
    let(:view_files) do
      Rails.root.glob("app/{views,components}/**/*").select(&:file?).reject { |file| file.to_s.match?(/mailer|design_system/) }
    end

    it "has no literal colour, style attribute or font-family in the views and components" do
      offenders = view_files.select { |file| file.read.match?(/#[0-9a-fA-F]{6}\b|\brgba?\(|\sstyle=|font-family/) }

      expect(offenders.map(&:to_s)).to be_empty
    end

    it "has no literal colour, font family or pixel radius in the stylesheets outside the token file" do
      sheets = Rails.root.glob("app/{assets/stylesheets,frontend}/**/*.css").reject { |file| file.read.include?(":root") }
      offenders = sheets.select do |file|
        file.read.match?(/#[0-9a-fA-F]{6}\b|\brgba?\(|font-family\s*+:\s*+(?!var\()|border-radius\s*:\s*[0-9.]+(px|rem|em)/)
      end

      expect(offenders.map(&:to_s)).to be_empty
    end

    it "takes every visible text of the landing (hero and presentation included) from config/locales" do
      get "/"
      texts = doc.css("main h1, main h2, main h3, main p, main li, main a, main label, main button, main legend, main [role=tab], main input[type=submit], header *, footer *")
                 .select { |node| node.element_children.empty? || %w[a button label].include?(node.name) }
                 .map { |node| (node["value"].presence || node["aria-label"].presence || node.text).squish }.reject(&:empty?)

      expect(texts).not_to be_empty
      expect(texts - locale_values).to be_empty
    end
  end

  describe "a signed-in user" do
    before { sign_in_via_form(email: email) }

    it "does not get the access panel on the landing: redirected away, behaviour of the routing ticket unchanged" do
      get "/"

      expect(response).to be_redirect
      expect(response.body).not_to include("data-access-panel")
      expect(response.body).not_to include("data-access-card")
    end

    it "is sent to the very same place as after signing in, in a single redirection" do
      dashboard = URI(response.location).path

      get "/"

      expect(URI(response.location).path).to eq(dashboard)
    end
  end
end

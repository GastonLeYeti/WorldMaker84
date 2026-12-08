require "rails_helper"

# Acceptance (ticket "Carte d'accès : composants AuthVisual et carte à onglets,
# onglet « Se connecter » et étapes « mot de passe oublié » / « nouveau mot de
# passe »"). The panel (AuthVisual + tabbed card) is what Devise renders on
# /users/sign_in, /users/password/new and /users/password/edit. Markup contract:
# see spec/support/access_panel_helpers.rb.
RSpec.describe "Access panel (sign-in tab, forgotten and new password steps)", type: :request do
  include AccountsHelpers
  include ResetMailHelpers
  include AccessPanelHelpers

  let(:known) { "player@example.com" }
  let(:unknown) { "nobody@example.com" }
  let!(:account) { create_user(email: known) }

  before { ActionMailer::Base.deliveries.clear }

  describe "the Devise routes render the same panel, one step each" do
    it "GET /users/sign_in shows the AuthVisual and the card, « Se connecter » tab selected, step sign_in" do
      get "/users/sign_in"

      expect(response).to have_http_status(:ok)
      expect(doc.css("[data-access-panel] [data-auth-visual]")).not_to be_empty
      expect(access_card).not_to be_nil
      expect(selected_tab_keys).to eq([ "sign_in" ])
      expect(visible_steps).to eq([ "sign_in" ])
    end

    it "GET /users/password/new shows the same panel at the « mot de passe oublié » step" do
      get "/users/password/new"

      expect(response).to have_http_status(:ok)
      expect(doc.css("[data-access-panel] [data-auth-visual]")).not_to be_empty
      expect(visible_steps).to eq([ "forgot_password" ])
    end

    it "GET /users/password/edit with a reset token shows the same panel at the « nouveau mot de passe » step" do
      token = reset_token_for(account)

      get "/users/password/edit", params: { reset_password_token: token }

      expect(response).to have_http_status(:ok)
      expect(doc.css("[data-access-panel] [data-auth-visual]")).not_to be_empty
      expect(visible_steps).to eq([ "reset_password" ])
      expect(doc.css("input[name='user[reset_password_token]']").map { |input| input["value"] }).to eq([ token ])
    end

    it "uses one and the same tab list on the three routes" do
      keys = [ "/users/sign_in", "/users/password/new", "/users/password/edit?reset_password_token=#{reset_token_for(account)}" ].map do |path|
        get path
        tab_keys
      end

      expect(keys.uniq.size).to eq(1)
    end

    it "has no separate sign-in or forgotten-password page: each route holds exactly one card and one tablist" do
      get "/users/password/new"

      expect(doc.css("[data-access-card]").size).to eq(1)
      expect(doc.css("[role=tablist]").size).to eq(1)
    end
  end

  describe "the card holds the « Se connecter » and « Créer un compte » tabs" do
    before { get "/users/sign_in" }

    it "has the « Se connecter » tab then the « Créer un compte » tab" do
      expect(tab_keys).to eq([ "sign_in", "sign_up" ])
    end

    it "has no dead link or tab: no empty href, no tab without a tabpanel" do
      links = access_card.css("a").map { |link| link["href"].to_s }

      expect(links).to all(satisfy { |href| href.present? && href != "#" })
      access_card.css("[role=tab]").each do |tab|
        expect(access_card.css("[role=tabpanel]##{tab['aria-controls']}")).not_to be_empty
      end
    end
  end

  describe "the tab list is a parameter of the card component" do
    # Contract: AccessCardComponent::TABS lists the tabs (Data objects with
    # `key` and `label`); the component takes `tabs:` (default TABS) and `step:`.
    let(:extra) { AccessCardComponent::Tab.new(key: :probe, label: "Probe") }

    def render_card(tabs) = ApplicationController.render(AccessCardComponent.new(step: :sign_in, tabs: tabs), layout: false)

    it "renders one more tab for one more entry, the other tabs and the sign-in step untouched" do
      base = Nokogiri::HTML.fragment(render_card(AccessCardComponent::TABS))
      more = Nokogiri::HTML.fragment(render_card(AccessCardComponent::TABS + [ extra ]))

      expect(more.css("[role=tab]").size).to eq(base.css("[role=tab]").size + 1)
      expect(more.css("[role=tab]").map { |tab| tab["data-tab-key"] }).to include("probe")
      expect(more.at_css("[data-step=sign_in]").to_html).to eq(base.at_css("[data-step=sign_in]").to_html)
    end
  end

  describe "forgotten password: no trace of the existence of an account" do
    def request_reset(email)
      reset!
      post "/users/password", params: { user: { email: email } }
      follow_if_redirected
    end

    it "answers a registered and an unknown address with the same status, the same message in the same card element, and the same structure" do
      request_reset(known)
      registered = [ response.status, card_message, normalized_body(known, unknown) ]
      expect(card_message).to include(I18n.t("devise.passwords.send_paranoid_instructions"))

      request_reset(unknown)
      stranger = [ response.status, card_message, normalized_body(known, unknown) ]

      expect(stranger).to eq(registered)
    end

    it "never echoes the submitted address nor any account hint in the card" do
      request_reset(unknown)

      expect(response.body).not_to include(unknown)
      expect(response.body).not_to match(/introuvable|inconnu|n'existe pas|not found/i)
    end

    it "sends the e-mail to the registered address only" do
      request_reset(unknown)
      request_reset(known)

      expect(ActionMailer::Base.deliveries.flat_map(&:to)).to eq([ known ])
    end
  end

  describe "an error of the card is tied to its field for screen readers" do
    it "re-renders the « nouveau mot de passe » step with the password field described by its error element" do
      token = reset_token_for(account)

      put "/users/password", params: { user: { reset_password_token: token, password: "short", password_confirmation: "other" } }

      expect(response.status).to be_in([ 200, 422 ])
      expect(visible_steps).to eq([ "reset_password" ])
      field = visible("[data-access-card] [data-step] input[type=password]").first
      ids = field["aria-describedby"].to_s.split
      expect(ids).not_to be_empty
      expect(ids.map { |id| doc.at_css("[id='#{id}']")&.text.to_s.strip }).to all(be_present)
    end

    it "never prints the submitted password back in the HTML" do
      token = reset_token_for(account)

      put "/users/password", params: { user: { reset_password_token: token, password: "short", password_confirmation: "other" } }

      expect(doc.css("input[type=password]").map { |input| input["value"].to_s }).to all(be_empty)
    end
  end

  describe "accessible HTML of the panel" do
    %w[/users/sign_in /users/password/new].each do |path|
      context "on #{path}" do
        before { get path }

        it "gives every field a label" do
          fields = visible_form_fields
          expect(fields).not_to be_empty
          fields.each do |field|
            expect(field["id"]).to be_present
            expect(doc.css("label[for='#{field['id']}']")).not_to be_empty
          end
        end

        it "uses real button or a elements as buttons (no role=button on another element, no click handler on a div or span)" do
          expect(access_card.css("[role=button]").map(&:name) - %w[button a]).to be_empty
          expect(access_card.css("div[onclick], span[onclick]")).to be_empty
          expect(access_card.css("button, input[type=submit]")).not_to be_empty
        end

        it "exposes tablist / tab / tabpanel with aria-selected true on the active tab only" do
          expect(access_card.css("[role=tablist]").size).to eq(1)
          tabs = access_card.css("[role=tab]")
          expect(tabs).not_to be_empty
          expect(tabs.map { |tab| tab["aria-selected"] }).to all(be_in(%w[true false]))
          expect(tabs.count { |tab| tab["aria-selected"] == "true" }).to eq(1)
          expect(access_card.css("[role=tabpanel]")).not_to be_empty
        end

        it "makes the AuthVisual decorative: hidden from screen readers or given an alternative text, with no account data" do
          visual = doc.at_css("[data-auth-visual]")

          expect(visual["aria-hidden"] == "true" || visual.css("img[alt]:not([alt=''])").any? || visual["role"] == "img" && visual["aria-label"].present?).to be(true)
          expect(visual.text).not_to include(known)
        end
      end
    end
  end

  describe "no regression of the sign-in behaviour" do
    it "signs an existing account in and redirects it away from the authentication pages (the dashboard is built by another ticket)" do
      sign_in_via_form(email: known)

      expect(response).to be_redirect
      expect(URI(response.location).path).not_to start_with("/users/sign_in", "/users/password")
    end

    it "redisplays the card with the same generic message for an unknown address and for a wrong password" do
      outcomes = [ unknown, known ].map do |email|
        reset!
        sign_in_via_form(email: email, password: "definitely not the password")
        follow_if_redirected
        expect(response.status).to be_in([ 200, 401, 422 ])
        expect(access_card).not_to be_nil
        expect(visible_steps).to eq([ "sign_in" ])
        [ response.status, card_message, normalized_body(known, unknown) ]
      end

      expect(outcomes.first).to eq(outcomes.last)
      expect(outcomes.first[1]).to be_present
    end
  end
end

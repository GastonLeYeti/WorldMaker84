require "rails_helper"

# Acceptance (ticket "Écran Inscription : onglet « Créer un compte » de la carte
# d'accès…"). The tab is added to the card of the ticket "Carte d'accès"
# (markup contract: spec/support/access_panel_helpers.rb). The readable
# identifier preview is computed in the browser; the server never receives it.
RSpec.describe "Access card: « Créer un compte » tab", type: :request do
  include AccountsHelpers
  include AccessPanelHelpers
  include SignUpTabHelpers

  describe "the preview never carries digits of the identifier" do
    def preview_texts = doc.css("[data-readable-id-preview]").map { |node| node.text.squish }

    it "shows ???? instead of the four digits in the initial state" do
      get "/users/sign_up"

      expect(preview_texts).not_to be_empty
      expect(preview_texts).to all(match(/-\?{4}/))
      expect(response.body).not_to match(/#[A-Z?]{3}-[0-9]{4}/)
    end

    it "still shows ???? after a refused sign-up" do
      submit_sign_up(pseudo: "", email: "nopseudo@example.com")

      expect(response.status).to be_in([ 200, 422 ])
      expect(preview_texts).to all(match(/-\?{4}/))
      expect(response.body).not_to match(/#[A-Z?]{3}-[0-9]{4}/)
    end

    it "has no form field carrying a readable identifier" do
      get "/users/sign_up"
      names = sign_up_form.css("input, select, textarea").map { |field| field["name"].to_s }

      expect(names.grep(/readable|identifiant|identifier|handle|tag/i)).to be_empty
      expect(sign_up_form.css("input[type=hidden]").map { |input| input["value"].to_s }.grep(/#[A-Z?]{3}-/)).to be_empty
    end
  end

  describe "the Devise addresses render the same panel with the matching tab" do
    it "GET /users/sign_up: « Créer un compte » selected, pseudo, e-mail and password fields, mention that the identifier is final" do
      get "/users/sign_up"

      expect(response).to have_http_status(:ok)
      expect(doc.css("[data-access-panel] [data-auth-visual]")).not_to be_empty
      expect(selected_tab_keys).to eq([ "sign_up" ])
      expect(visible_steps).to eq([ "sign_up" ])
      fields = sign_up_form.css("input[name^='user[']").map { |input| input["name"] }
      expect(fields).to include("user[email]", "user[password]", "user[#{pseudo_field_name}]")
      expect(doc.css("[data-access-card]").text).to match(/définitif/i)
    end

    it "GET /users/sign_in: « Se connecter » selected, the two tabs present" do
      get "/users/sign_in"

      expect(selected_tab_keys).to eq([ "sign_in" ])
      expect(tab_keys).to eq(%w[sign_in sign_up])
    end

    it "keeps the same two tabs, sign_in first, on /users/sign_up" do
      get "/users/sign_up"

      expect(tab_keys).to eq(%w[sign_in sign_up])
    end

    it "takes the tab labels and the final-identifier mention from config/locales" do
      get "/users/sign_up"
      texts = doc.css("[data-access-card] [role=tab], [data-access-card] label, [data-access-card] [data-readable-id-preview] *, [data-access-card] button")
                 .select { |node| node.element_children.empty? }.map { |node| node.text.squish }.reject(&:empty?)

      expect(texts - locale_values).to be_empty
    end
  end

  describe "a refused sign-up (empty pseudo)" do
    before { submit_sign_up(pseudo: "", email: "keep@example.com", password: valid_password) }

    it "creates no account and redisplays the card on the « Créer un compte » tab" do
      expect(User.where(email: "keep@example.com")).to be_empty
      expect(response.status).to be_in([ 200, 422 ])
      expect(selected_tab_keys).to eq([ "sign_up" ])
      expect(visible_steps).to eq([ "sign_up" ])
    end

    it "puts the error next to the pseudo field and ties it to the field (aria-describedby)" do
      ids = pseudo_input["aria-describedby"].to_s.split
      error_ids = ids.reject { |id| id == doc.at_css("[data-readable-id-preview]")&.[]("id") }

      expect(error_ids).not_to be_empty
      expect(error_ids.map { |id| doc.at_css("[id='#{id}']")&.text.to_s.squish }).to all(be_present)
    end

    it "keeps the e-mail typed, and never prints the password back" do
      expect(sign_up_form.at_css("input[name='user[email]']")["value"]).to eq("keep@example.com")
      expect(sign_up_form.css("input[type=password]").map { |input| input["value"].to_s }).to all(be_empty)
      expect(response.body).not_to include(valid_password)
    end
  end

  describe "a refused sign-up keeps the pseudo too (refused for another reason)" do
    it "keeps the pseudo typed when the password is too short" do
      submit_sign_up(pseudo: "Gaston", email: "short@example.com", password: "short")

      expect(response.status).to be_in([ 200, 422 ])
      expect(pseudo_input["value"]).to eq("Gaston")
      expect(sign_up_form.at_css("input[name='user[email]']")["value"]).to eq("short@example.com")
    end
  end

  describe "accessible HTML of the tab" do
    before { get "/users/sign_up" }

    it "gives every field a label" do
      fields = visible_form_fields

      expect(fields).not_to be_empty
      fields.each do |field|
        expect(field["id"]).to be_present
        expect(doc.css("label[for='#{field['id']}']")).not_to be_empty
      end
    end

    it "uses real button or a elements as buttons" do
      expect(access_card.css("[role=button]").map(&:name) - %w[button a]).to be_empty
      expect(access_card.css("div[onclick], span[onclick]")).to be_empty
      expect(sign_up_form.css("button, input[type=submit]")).not_to be_empty
    end

    it "marks exactly one tab aria-selected=true, the « Créer un compte » one" do
      tabs = access_card.css("[role=tab]")

      expect(tabs.map { |tab| tab["aria-selected"] }).to all(be_in(%w[true false]))
      expect(tabs.select { |tab| tab["aria-selected"] == "true" }.map { |tab| tab["data-tab-key"] }).to eq([ "sign_up" ])
    end

    it "announces the preview: tied to the pseudo field by aria-describedby, or an aria-live region" do
      preview = doc.at_css("[data-readable-id-preview]")
      described = pseudo_input["aria-describedby"].to_s.split.include?(preview["id"].to_s) && preview["id"].present?
      live = preview["aria-live"].present? || preview.ancestors.any? { |node| node.element? && node["aria-live"].present? }

      expect(described || live).to be(true)
    end
  end

  describe "a valid sign-up through the card form" do
    it "creates the account, whose readable identifier is the server's, with the outcome of the back ticket (redirection, no regression)" do
      submit_sign_up(pseudo: "Gaston", email: "new@example.com")
      user = User.find_by(email: "new@example.com")

      expect(user).not_to be_nil
      expect(response).to be_redirect
      identifier = user.attributes.values.grep(String).find { |value| value.match?(/\A#[A-Z]{3}-[0-9]{4}\z/) }
      expect(identifier).to match(/\A#GAN-[0-9]{4}\z/)
    end

    it "never takes an identifier posted by the interface: a forged readable-identifier field is ignored" do
      get "/users/sign_up"
      form = sign_up_form
      params = form.css("input[name]").to_h { |input| [ input["name"], input["value"].to_s ] }
      params["user[#{pseudo_field_name}]"] = "Mallory"
      params["user[email]"] = "mallory@example.com"
      params["user[password]"] = valid_password
      params["user[password_confirmation]"] = valid_password if params.key?("user[password_confirmation]")
      post form["action"], params: params.merge("user[readable_id]" => "#ADM-0001", "readable_id" => "#ADM-0001")

      user = User.find_by!(email: "mallory@example.com")
      expect(user.attributes.values).not_to include("#ADM-0001")
    end
  end

  describe "design system and locale usage" do
    let(:files) { Rails.root.glob("app/{views,components}/**/*").select(&:file?).reject { |file| file.to_s.match?(/mailer|design_system/) } }

    it "has no literal colour, style attribute or font-family in the views and components" do
      expect(files.select { |file| file.read.match?(/#[0-9a-fA-F]{6}\b|\brgba?\(|\sstyle=|font-family/) }.map(&:to_s)).to be_empty
    end

    it "has no literal colour, font family or pixel radius in the stylesheets outside the token file" do
      sheets = Rails.root.glob("app/{assets/stylesheets,frontend}/**/*.css").reject { |file| file.read.include?(":root") }
      offenders = sheets.select do |file|
        file.read.match?(/#[0-9a-fA-F]{6}\b|\brgba?\(|font-family\s*:\s*+(?!var\()|border-radius\s*:\s*[0-9.]+(px|rem|em)/)
      end

      expect(offenders.map(&:to_s)).to be_empty
    end
  end
end

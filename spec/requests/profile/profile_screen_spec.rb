require "rails_helper"

# Acceptance (ticket "Écran Profil conforme à la maquette : identité et
# identifiant lisible à copier"). The profile route and the field names are
# discovered (spec/support/profile_helpers.rb, copied from the profile ticket
# branch). Labels are those of the « Profil » mock-up, in French.
#
# Contract asked of the developer (stated in the ticket comment): the copy
# control is the `button` whose accessible name contains « Copier »; a
# confirmation region (aria-live or role status/alert) exists on the page; the
# copy itself is done by JavaScript with navigator.clipboard.
RSpec.describe "Profile screen (identity)", type: :request do
  include ProfileHelpers

  let!(:account) { create_account(pseudo: "Gaston", email: "gaston@example.test") }
  let!(:other) { create_account(pseudo: "Berthe", email: "berthe@example.test") }
  let(:page) { Nokogiri::HTML(response.body) }

  def visible_text_of(selector) = page.css(selector).map { |node| (node["aria-label"].presence || node.text).strip }.reject(&:empty?)

  def fr_values(node = YAML.load_file(Rails.root.join("config/locales/fr.yml")))
    node.is_a?(Hash) ? node.values.flat_map { |value| fr_values(value) } : [ node.to_s.strip ]
  end

  before do
    sign_in_account(account)
    column = readable_id_column(account)
    User.where(id: account.id).update_all(column => "#GAN-4821")
    get profile_path
  end

  describe "the identity blocks of the mock-up" do
    it "answers 200" do
      expect(response).to have_http_status(:ok)
    end

    [ "Pseudo", "Identifiant", "Copier", "Adresse e-mail", "Enregistrer", "Changer le mot de passe" ].each do |label|
      it "shows the label « #{label} »" do
        expect(page.text).to include(label)
      end
    end

    it "shows the pseudo and the readable identifier #GAN-4821" do
      values = page.css("input").map { |input| input["value"] }.join(" ") + page.text

      expect(values).to include("Gaston")
      expect(page.text.gsub("‑", "-")).to include("#GAN-4821")
    end

    it "associates a label with every field" do
      fields = page.css("input:not([type=hidden]):not([type=submit])")

      expect(fields).not_to be_empty
      expect(fields.map { |field| field["id"] }).to all(be_present)
      fields.each { |field| expect(page.css("label[for='#{field['id']}']")).not_to be_empty }
    end
  end

  describe "no data of another account" do
    it "contains neither the pseudo nor the e-mail of another account" do
      expect(response.body).not_to include("Berthe")
      expect(response.body).not_to include("berthe@example.test")
    end
  end

  describe "no fake block for what other tickets deliver" do
    [ /Historique des parties/i, /Notifications? par e-mail/i, /parties menées sont supprimées/i ].each do |pattern|
      it "shows nothing matching #{pattern.inspect}" do
        expect(page.text).not_to match(pattern)
      end
    end

    it "shows no button for them either" do
      names = visible_text_of("button, input[type=submit], a")

      expect(names.grep(/historique|notification/i)).to be_empty
    end
  end

  describe "the copy button" do
    let(:copy_button) { page.css("button").find { |button| (button["aria-label"].presence || button.text).to_s.match?(/Copier/) } }

    it "is a real button element" do
      expect(copy_button).not_to be_nil
    end

    it "has an accessible name" do
      name = (copy_button["aria-label"].presence || copy_button.text).to_s.strip

      expect(name).not_to be_empty
    end

    it "is not a submit button of a form (it copies, it sends nothing)" do
      expect(copy_button["type"]).to eq("button")
    end

    it "exposes a confirmation region for assistive technologies (aria-live or role status)" do
      expect(page.css("[aria-live], [role='status'], [role='alert']")).not_to be_empty
    end

    it "is backed by JavaScript that uses the clipboard API" do
      sources = Rails.root.glob("app/{javascript,frontend}/**/*.{js,jsx,ts,tsx}").map(&:read).join("\n")

      expect(sources).to match(/clipboard/)
    end
  end

  describe "no hard-coded colour, font, radius or interface text" do
    it "has no literal colour nor style attribute in the views" do
      views = Rails.root.glob("app/views/**/*").select(&:file?).reject { |file| file.to_s.match?(/mailer/) }

      expect(views.select { |file| file.read.match?(/#[0-9a-fA-F]{6}\b|\brgba?\(|\sstyle=|font-family/) }.map(&:to_s)).to be_empty
    end

    it "has no literal colour, font family or pixel radius in stylesheets outside the token file" do
      sheets = Rails.root.glob("app/{assets/stylesheets,frontend}/**/*.css").reject { |file| file.read.include?(":root") }
      offenders = sheets.select { |file| file.read.match?(/#[0-9a-fA-F]{6}\b|\brgba?\(|font-family\s*+:\s*+(?!var\()|border-radius\s*:\s*[0-9.]+(px|rem|em)/) }

      expect(offenders.map(&:to_s)).to be_empty
    end

    it "takes the labels, buttons and headings from config/locales/fr.yml" do
      texts = visible_text_of("label, button, h1, h2, h3, legend")

      expect(texts).not_to be_empty
      expect(texts - fr_values).to be_empty
    end
  end
end

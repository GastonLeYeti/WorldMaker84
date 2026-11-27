require "rails_helper"
require "digest"

# Acceptance (ticket "Avatar de profil généré à partir du pseudo (sans
# téléversement)"). The profile route and fields are discovered
# (spec/support/profile_helpers.rb). No example fixes a number of letters.
#
# Contract asked of the developer (stated in the ticket comment): the avatar
# component renders a root element carrying the attribute `data-avatar`, whose
# markup derives from the pseudo only.
RSpec.describe "Generated avatar on the profile page", type: :request do
  include ProfileHelpers

  let!(:account) { create_account(pseudo: "Gaston", email: "gaston@example.test") }

  def avatar_of(user)
    sign_in_account(user)
    get profile_path
    Nokogiri::HTML(response.body).at_css("[data-avatar]")
  end

  def avatar_html(user) = avatar_of(user)&.to_html.to_s

  describe "no upload of any kind" do
    it "has no route to upload or change an avatar" do
      routes = Rails.application.routes.routes.map { |route| route.path.spec.to_s }

      expect(routes.grep(/avatar/i)).to be_empty
    end

    it "shows no « Changer l'avatar » control nor file field on the profile page" do
      sign_in_account(account)
      get profile_path
      page = Nokogiri::HTML(response.body)

      expect(page.text).not_to match(/changer l.avatar|modifier l.avatar|téléverser/i)
      expect(page.css("input[type=file]")).to be_empty
      avatar_controls = page.css("button, a, [role=button]").select do |node|
        [ node["aria-label"], node["title"], node.text ].compact.any? { |label| label.match?(/avatar/i) }
      end
      expect(avatar_controls).to be_empty
    end

    it "stores no file when a forged profile modification carries an image" do
      sign_in_account(account)
      action, name = pseudo_field
      image = Rack::Test::UploadedFile.new(StringIO.new("GIF89a"), "image/gif", original_filename: "avatar.gif")
      before = Dir.glob(Rails.root.join("{storage,tmp/storage,public/uploads}/**/*")).select { |path| File.file?(path) }.size

      patch action, params: { name => "Éloïse", "avatar" => image, "user[avatar]" => image }

      expect(Dir.glob(Rails.root.join("{storage,tmp/storage,public/uploads}/**/*")).select { |path| File.file?(path) }.size).to eq(before)
      expect(User.column_names.grep(/avatar/i)).to be_empty
    end
  end

  describe "the avatar derives from the pseudo only" do
    it "is present on the profile page" do
      expect(avatar_of(account)).not_to be_nil
    end

    it "is identical for two accounts with the same pseudo" do
      twin = create_account(pseudo: "Gaston", email: "twin@example.test")
      first = avatar_html(account)
      reset!

      expect(first).not_to be_empty
      expect(avatar_html(twin)).to eq(first)
    end

    it "differs for an account with another pseudo" do
      mira = create_account(pseudo: "Mira", email: "mira@example.test")
      gaston = avatar_html(account)
      reset!

      expect(avatar_html(mira)).not_to eq(gaston)
    end

    it "follows a pseudo change: « Gaston » becoming « Mira » renders the avatar of « Mira »" do
      mira = create_account(pseudo: "Mira", email: "mira@example.test")
      expected = avatar_html(mira)
      reset!
      account.update_columns(pseudo_column => "Mira")

      expect(avatar_html(account)).to eq(expected)
    end
  end

  describe "robustness on any accepted pseudo" do
    [ "É", "élodie", "42", "x_y" ].each do |pseudo|
      it "renders a non-empty avatar for « #{pseudo} » without error" do
        user = create_account(pseudo: pseudo, email: "p#{SecureRandom.hex(3)}@example.test")
        node = avatar_of(user)

        expect(response).to have_http_status(:ok)
        expect(node).not_to be_nil
        expect(node.text.strip.presence || node.css("svg, img").presence).to be_present
      end
    end
  end

  describe "privacy of the avatar markup" do
    let(:html) { avatar_html(account) }
    let(:email) { account.email }

    it "does not contain the e-mail address" do
      expect(html).not_to be_empty
      expect(html).not_to include(email)
    end

    it "does not contain a digest of the e-mail address (MD5, SHA-1, SHA-256)" do
      [ Digest::MD5, Digest::SHA1, Digest::SHA256 ].each do |algorithm|
        expect(html.downcase).not_to include(algorithm.hexdigest(email.downcase.strip))
      end
    end

    it "points to no third-party domain" do
      expect(html).not_to be_empty
      expect(html).not_to match(%r{(https?:)?//[a-z0-9.-]+\.[a-z]{2,}}i)
    end
  end

  describe "accessibility of the avatar" do
    let(:node) { avatar_of(account) }

    it "is hidden from assistive technologies or named after the pseudo" do
      hidden = node["aria-hidden"] == "true"
      named = (node["aria-label"] || node["alt"] || node.at_css("img[alt]")&.[]("alt") || node.at_css("title")&.text).to_s == "Gaston"

      expect(hidden || named).to be(true)
    end

    it "is not focusable, since it is not interactive" do
      expect(node["tabindex"]).to be_nil
      expect(node.name).not_to be_in(%w[a button input])
      expect(node.css("a, button, input, [tabindex]")).to be_empty
    end
  end

  describe "design system compliance" do
    it "uses no inline style nor literal colour in the avatar markup" do
      html = avatar_html(account)

      expect(html).not_to be_empty
      expect(html).not_to match(/\sstyle=|#[0-9a-fA-F]{6}\b|\brgba?\(/)
    end

    it "uses no literal colour in the component files that render the avatar" do
      files = Rails.root.glob("app/{views,components,assets/stylesheets,frontend}/**/*avatar*").select(&:file?)

      expect(files).not_to be_empty
      expect(files.select { |file| file.read.match?(/\sstyle=|#[0-9a-fA-F]{6}\b|\brgba?\(/) }.map(&:to_s)).to be_empty
    end
  end
end

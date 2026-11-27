require "rails_helper"

# Acceptance (ticket "E-mails Devise habillés : réinitialisation de mot de
# passe, changement de mot de passe et d'e-mail (HTML + texte brut)").
# The delivered messages are read through ActionMailer::Base.deliveries (the
# :test delivery method). The pseudo column belongs to the sign-up ticket and is
# discovered; design tokens are read from docs/design-system-worldmaker84.md.
RSpec.describe "Devise e-mails", type: :request do
  include DesignTokensHelpers

  let(:password) { "correct horse battery staple" }
  let(:email) { "gaston@example.test" }
  let(:pseudo_column) { (User.column_names & %w[pseudo nickname username]).first }
  let(:url_pattern) { %r{https?://[^\s"'<>]+reset_password_token=[^\s"'<>]+} }

  def create_account(address, pseudo: "Gaston")
    attributes = { email: address, password: password }
    attributes[pseudo_column] = pseudo if pseudo_column
    User.create!(attributes)
  end

  let!(:account) { create_account(email) }

  def other_members
    %w[mira@example.test bruno@example.test].map { |address| create_account(address, pseudo: address[/\A\w+/]) }
  end

  def request_reset_for(address)
    ActionMailer::Base.deliveries.clear
    post "/users/password", params: { user: { email: address } }
    ActionMailer::Base.deliveries.last
  end

  def html_of(mail) = Nokogiri::HTML(mail.html_part&.body&.decoded.to_s)
  def text_of(mail) = mail.text_part&.body&.decoded.to_s

  let(:reset_mail) { request_reset_for(email) }

  describe "the password reset e-mail" do
    before { other_members }

    it "has a single recipient: the holder of the account" do
      expect(reset_mail.to).to eq([ email ])
      expect(reset_mail.cc.to_a + reset_mail.bcc.to_a).to be_empty
    end

    it "is sent from the service address read from the configuration" do
      expect(reset_mail.from).to eq([ Mail::Address.new(Devise.mailer_sender).address ])
    end

    it "has no Reply-To header" do
      expect(reset_mail.reply_to).to be_blank
    end

    it "contains no other member's address, in the parts or in the headers" do
      %w[mira@example.test bruno@example.test].each do |address|
        expect(reset_mail.to_s).not_to include(address)
      end
    end

    it "contains no password" do
      expect(reset_mail.to_s).not_to include(password)
    end

    it "is a multipart message with an HTML part and a plain text part" do
      expect(reset_mail).to be_multipart
      expect(reset_mail.html_part).not_to be_nil
      expect(reset_mail.text_part).not_to be_nil
    end

    it "carries the same reset address in both parts, copied in clear in the text part" do
      text_url = text_of(reset_mail)[url_pattern]
      html_urls = html_of(reset_mail).css("a[href]").map { |link| link["href"] }.grep(url_pattern)

      expect(text_url).not_to be_nil
      expect(html_urls).to include(text_url)
    end

    it "opens the new-password page with a valid token and lets the password be changed" do
      url = text_of(reset_mail)[url_pattern]
      expect(url).not_to be_nil
      get URI(url).request_uri

      expect(response).to have_http_status(:ok)
      token = Nokogiri::HTML(response.body).at_css("input[name='user[reset_password_token]']")&.[]("value")
      expect(token).to be_present

      put "/users/password", params: { user: { reset_password_token: token, password: "brand new passphrase 42",
                                               password_confirmation: "brand new passphrase 42" } }

      expect(account.reload.valid_password?("brand new passphrase 42")).to be(true)
    end

    it "uses the host of the e-mail links configuration" do
      host = Rails.application.config.action_mailer.default_url_options[:host]

      url = text_of(reset_mail)[url_pattern]

      expect(url).not_to be_nil
      expect(URI(url).host).to eq(host)
    end
  end

  describe "HTML escaping of the pseudo" do
    let(:hostile) { "<img src=x onerror=alert(1)>" }

    before { skip_unless_pseudo }

    def skip_unless_pseudo
      raise "users has no pseudo column" unless pseudo_column
    end

    before { account.update_columns(pseudo_column => hostile) }

    it "shows the pseudo as escaped text in the HTML reset e-mail" do
      document = html_of(reset_mail)

      expect(document.css("img[onerror], img[src='x']")).to be_empty
      expect(document.text).to include(hostile)
    end

    it "shows the pseudo as escaped text in the HTML password change notification" do
      document = Nokogiri::HTML(DeviseMailer.password_change(account, {}).message.html_part.body.decoded)

      expect(document.css("img[onerror], img[src='x']")).to be_empty
      expect(document.text).to include(hostile)
    end

    it "keeps the pseudo as is, with no interpreted tag, in the plain text part" do
      expect(text_of(reset_mail)).to include(hostile)
      expect(text_of(reset_mail)).not_to include("&lt;")
    end
  end

  describe "texts" do
    let(:messages) do
      [ reset_mail, DeviseMailer.password_change(account, {}).message, DeviseMailer.email_changed(account, {}).message ]
    end

    it "have French subjects, not the English Devise defaults" do
      expect(messages.map(&:subject)).to all(satisfy { |subject| subject.present? && subject.exclude?("translation missing") })
      expect(messages.map(&:subject).join(" ")).not_to match(/Reset password|Password Changed|Email Changed|Password change/i)
    end

    it "contain no English Devise sentence nor missing translation, in any part" do
      english = /Hello|Someone has requested|Change my password|If you didn't request|has been changed|translation missing/i

      messages.each do |message|
        expect([ text_of(message), html_of(message).text ].join).not_to match(english)
      end
    end

    it "fail the suite when a translation key is missing (raise_on_missing_translations)" do
      expect(Rails.application.config.i18n.raise_on_missing_translations).to be(true)
    end

    it "have no hard-coded text in the mailer templates and layouts" do
      files = Rails.root.glob("app/views/{devise/mailer,layouts}/**/*").select(&:file?).select { |file| file.to_s.match?(/mailer/) }
      expect(files).not_to be_empty
      offenders = files.select do |file|
        visible = file.read.gsub(/<%.*?%>/m, "").gsub(%r{<style.*?</style>}m, "").gsub(/<!--.*?-->/m, "").gsub(/<[^>]*>/m, "")
        visible.match?(/\p{L}{2,}/)
      end

      expect(offenders.map(&:to_s)).to be_empty
    end
  end

  describe "the HTML part" do
    let(:html) { html_of(reset_mail).to_html }

    it "uses only colours of the design system tokens (parchment for the body)" do
      colours = html.scan(DesignTokensHelpers::COLOR_PATTERN).map { |value| normalize_color(value) }.uniq

      expect(colours).not_to be_empty
      expect(colours - documented_color_values).to be_empty
    end

    it "keeps inline styles inside the e-mail templates only, never in the application views" do
      views = Rails.root.glob("app/views/**/*").select(&:file?).reject { |file| file.to_s.match?(/mailer/) }

      expect(views.select { |file| file.read.match?(/\sstyle=/) }.map(&:to_s)).to be_empty
    end
  end

  describe "accessibility of the HTML reset e-mail" do
    let(:document) { html_of(reset_mail) }

    it "declares the French language" do
      expect(document.at_css("html")&.[]("lang").to_s).to start_with("fr")
    end

    it "gives the reset link an explicit label (never « cliquez ici »)" do
      link = document.css("a[href]").find { |anchor| anchor["href"].match?(url_pattern) }

      expect(link).not_to be_nil
      expect(link.text.strip).not_to be_empty
      expect(link.text).not_to match(/cliquez ici|click here|ici\z/i)
    end

    it "copies the complete address in clear under the link" do
      address = text_of(reset_mail)[url_pattern]
      expect(address).not_to be_nil
      outside_links = document.xpath("//text()[not(ancestor::a)]").map(&:text).join(" ")
      inside_links = document.css("a").map(&:text).join(" ")

      expect(outside_links + inside_links).to include(address)
    end

    it "gives every image an alternative text" do
      expect(document.css("img:not([alt])")).to be_empty
    end
  end
end

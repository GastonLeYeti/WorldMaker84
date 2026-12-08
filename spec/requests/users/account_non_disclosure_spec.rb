require "rails_helper"

# Acceptance (ticket "Connexion, deconnexion et mot de passe oublie sans
# divulgation de l'existence d'un compte"): nothing in a response may tell an
# attacker whether an address is registered (account enumeration).
RSpec.describe "Account non-disclosure", type: :request do
  include AccountsHelpers
  include ResetMailHelpers

  let(:known) { "player@example.com" }
  let(:unknown) { "nobody@example.com" }

  before do
    ActionMailer::Base.deliveries.clear
    create_user(email: known)
  end

  describe "configuration guard" do
    it "enables Devise paranoid mode" do
      expect(Devise.paranoid).to be(true)
    end

    it "sets config.paranoid = true, uncommented, in the Devise initializer" do
      lines = code_lines("config/initializers/devise.rb").map(&:strip)

      expect(lines).to include("config.paranoid = true")
    end
  end

  describe "forgotten password, HTML" do
    def request_reset_html(email)
      reset!
      post "/users/password", params: { user: { email: email } }
      observable_response_after_redirect(known, unknown)
    end

    it "answers an unknown address exactly as a registered one (status, redirection, message, body)" do
      expect(request_reset_html(unknown)).to eq(request_reset_html(known))
    end

    it "never answers with a validation error for an unknown address" do
      request_reset_html(unknown)

      expect(response.status).to be < 400
    end

    it "shows the neutral message to both visitors" do
      [ known, unknown ].each do |email|
        request_reset_html(email)
        expect(CGI.unescapeHTML(response.body)).to include(I18n.t("devise.passwords.send_paranoid_instructions"))
      end
    end

    it "sends a single e-mail overall, to the registered address only" do
      request_reset_html(unknown)
      request_reset_html(known)

      expect(ActionMailer::Base.deliveries.size).to eq(1)
      expect(ActionMailer::Base.deliveries.first.to).to eq([ known ])
    end

    it "treats the address case-insensitively without revealing it" do
      expect(request_reset_html(known.upcase)).to eq(request_reset_html(unknown.upcase))
    end
  end

  describe "forgotten password, JSON" do
    def request_reset_json(email)
      reset!
      post "/users/password", params: { user: { email: email } }.to_json,
                              headers: { "CONTENT_TYPE" => "application/json", "ACCEPT" => "application/json" }
      observable_response(known, unknown)
    end

    it "answers an unknown address exactly as a registered one (status, redirection, body)" do
      expect(request_reset_json(unknown)).to eq(request_reset_json(known))
    end

    it "never answers with an error for an unknown address" do
      request_reset_json(unknown)

      expect(response.status).to be < 400
      expect(response.body).not_to match(/not found|invalid|errors?/i)
    end

    it "sends a single e-mail overall, to the registered address only" do
      request_reset_json(unknown)
      request_reset_json(known)

      expect(ActionMailer::Base.deliveries.map(&:to)).to eq([ [ known ] ])
    end
  end

  describe "sign-in" do
    let(:wrong_password) { "definitely not the password" }

    def failed_sign_in(email)
      reset!
      sign_in_via_form(email: email, password: wrong_password)
      observable_response(known, unknown)
    end

    it "opens no session for an unknown address nor for a wrong password" do
      failed_sign_in(unknown)
      expect(signed_in?).to be(false)

      failed_sign_in(known)
      expect(signed_in?).to be(false)
    end

    it "answers an unknown address exactly as a wrong password (status, message, body)" do
      expect(failed_sign_in(unknown)).to eq(failed_sign_in(known))
    end

    it "answers identically in JSON" do
      json = lambda do |email|
        reset!
        post "/users/sign_in", params: { user: { email: email, password: wrong_password } }.to_json,
                               headers: { "CONTENT_TYPE" => "application/json", "ACCEPT" => "application/json" }
        observable_response(known, unknown)
      end

      expect(json.call(unknown)).to eq(json.call(known))
    end
  end
end

require "rails_helper"

# Acceptance (ticket "Connexion, deconnexion et mot de passe oublie sans
# divulgation de l'existence d'un compte"): sign-out invalidates the
# remember-me cookie, reset links are single-use and time-bound, and the reset
# e-mail comes from the service address.
RSpec.describe "Sign-out and reset link lifecycle", type: :request do
  include AccountsHelpers
  include ResetMailHelpers
  include ActiveSupport::Testing::TimeHelpers

  let(:email) { "player@example.com" }
  let(:old_password) { valid_password }
  let(:new_password) { "another long passphrase 42" }
  let(:other_password) { "yet another passphrase 77" }

  before { create_user(email: email) }

  describe "sign-out with remember-me" do
    def sign_in_remembered
      post "/users/sign_in", params: { user: { email: email, password: old_password, remember_me: "1" } }
      cookies["remember_user_token"]
    end

    it "sets the remember-me cookie at sign-in (control)" do
      expect(sign_in_remembered).to be_present
    end

    it "removes the remember-me cookie at sign-out" do
      sign_in_remembered
      delete "/users/sign_out"

      expect(cookies["remember_user_token"]).to be_blank
    end

    it "leaves the visitor signed out" do
      sign_in_remembered
      delete "/users/sign_out"

      expect(signed_in?).to be(false)
    end

    it "accepts the remember-me cookie before sign-out on a fresh session (control)" do
      token = sign_in_remembered
      reset!
      cookies["remember_user_token"] = token

      expect(signed_in?).to be(true)
    end

    it "refuses a replayed remember-me cookie after sign-out, on a fresh session" do
      token = sign_in_remembered
      delete "/users/sign_out"
      reset!
      cookies["remember_user_token"] = token

      expect(signed_in?).to be(false)
    end
  end

  describe "reset link" do
    it "changes the password once and refuses the same link a second time" do
      token = request_reset_token(email)

      reset_password_with(token, new_password)
      expect(response).to be_redirect

      reset!
      reset_password_with(token, other_password)
      expect(response).to have_http_status(:unprocessable_entity)

      reset!
      sign_in_via_form(email: email, password: other_password)
      expect(signed_in?).to be(false)
      reset!
      sign_in_via_form(email: email, password: new_password)
      expect(signed_in?).to be(true)
    end

    it "refuses a forged token and changes nothing" do
      request_reset_token(email)
      reset_password_with("forged-token", new_password)

      expect(response).to have_http_status(:unprocessable_entity)
      sign_in_via_form(email: email, password: old_password)
      expect(signed_in?).to be(true)
    end

    it "is accepted just before the configured validity delay (control)" do
      token = request_reset_token(email)

      travel_to(Devise.reset_password_within.from_now - 1.minute) do
        reset_password_with(token, new_password)
        expect(response).to be_redirect
      end
    end

    it "is refused after the configured validity delay and keeps the old password" do
      token = request_reset_token(email)

      travel_to(Devise.reset_password_within.from_now + 1.minute) do
        reset_password_with(token, new_password)
        expect(response).to have_http_status(:unprocessable_entity)

        reset!
        sign_in_via_form(email: email, password: new_password)
        expect(signed_in?).to be(false)
        sign_in_via_form(email: email, password: old_password)
        expect(signed_in?).to be(true)
      end
    end

    it "refuses the old password and accepts the new one after a successful reset" do
      reset_password_with(request_reset_token(email), new_password)

      reset!
      sign_in_via_form(email: email, password: old_password)
      expect(signed_in?).to be(false)
      sign_in_via_form(email: email, password: new_password)
      expect(signed_in?).to be(true)
    end
  end

  describe "reset e-mail" do
    let(:mail) do
      request_reset_token(email)
      ActionMailer::Base.deliveries.last
    end

    it "is sent from the configured service address" do
      service_address = Devise.mailer_sender.to_s[/<?([^<>\s]+@[^<>\s]+)>?/, 1]

      expect(mail.from).to eq([ service_address ])
      expect(mail.from).not_to include(email)
    end

    it "carries no Reply-To header" do
      expect(mail.reply_to).to be_blank
      expect(mail.header["Reply-To"]).to be_nil
    end

    it "is addressed to the account holder only" do
      expect(mail.to).to eq([ email ])
      expect(mail.cc).to be_blank
      expect(mail.bcc).to be_blank
    end
  end
end

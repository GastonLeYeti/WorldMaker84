require "rails_helper"

# Acceptance: sign-in, sign-up and sign-out endpoints (ticket "Installer
# Devise", criteria 3 and 5).
RSpec.describe "Authentication endpoints", type: :request do
  include AccountsHelpers

  let(:email) { "player@example.com" }

  describe "as an anonymous visitor" do
    it "serves GET /users/sign_in with status 200" do
      get "/users/sign_in"

      expect(response).to have_http_status(:ok)
    end

    it "serves GET /users/sign_up with status 200" do
      get "/users/sign_up"

      expect(response).to have_http_status(:ok)
    end

    it "serves GET /users/password/new with status 200" do
      get "/users/password/new"

      expect(response).to have_http_status(:ok)
    end
  end

  describe "sign-in with the right password" do
    before { create_user(email: email) }

    it "redirects after POST /users/sign_in" do
      sign_in_via_form(email: email)

      expect(response).to have_http_status(:found)
    end

    it "recognises the user as signed in on the next request" do
      sign_in_via_form(email: email)

      expect(signed_in?).to be(true)
    end
  end

  describe "sign-in with a wrong password" do
    before { create_user(email: email) }

    it "opens no session" do
      sign_in_via_form(email: email, password: "definitely not the password")

      expect(signed_in?).to be(false)
    end

    it "redisplays the sign-in form" do
      sign_in_via_form(email: email, password: "definitely not the password")

      expect(response.status).to be_in([ 200, 422 ])
      expect(response.body).to include('action="/users/sign_in"')
    end

    it "shows an error message" do
      sign_in_via_form(email: email, password: "definitely not the password")

      message = I18n.t("devise.failure.invalid", authentication_keys: User.human_attribute_name(:email))
      expect(CGI.unescapeHTML(response.body)).to include(message)
    end

    it "opens no session for an unknown e-mail either" do
      sign_in_via_form(email: "nobody@example.com")

      expect(signed_in?).to be(false)
    end
  end

  describe "sign-up" do
    let(:params) do
      { user: { pseudo: "Player", email: email, password: valid_password, password_confirmation: valid_password } }
    end

    it "creates the user on POST /users" do
      expect { post "/users", params: params }.to change { User.count }.by(1)
    end

    it "stores only a digest of the password" do
      post "/users", params: params

      expect(User.find_by!(email: email).encrypted_password).not_to eq(valid_password)
    end

    it "creates no user when the password is too short" do
      short = { user: { email: email, password: "abc", password_confirmation: "abc" } }

      expect { post "/users", params: short }.not_to change { User.count }
    end

    it "ignores forged attributes that Devise does not permit" do
      forged_digest = BCrypt::Password.create("forged-password").to_s
      forged = params.deep_merge(user: { encrypted_password: forged_digest, reset_password_token: "forged-token" })
      post "/users", params: forged

      user = User.find_by!(email: email)
      expect(user.encrypted_password).not_to eq(forged_digest)
      expect(user.reset_password_token).to be_nil
    end
  end

  describe "sign-out" do
    before do
      create_user(email: email)
      sign_in_via_form(email: email)
    end

    it "redirects after DELETE /users/sign_out" do
      delete "/users/sign_out"

      expect(response).to have_http_status(:see_other).or have_http_status(:found)
    end

    it "no longer recognises the user on the next request" do
      delete "/users/sign_out"

      expect(signed_in?).to be(false)
    end

    it "does not sign out on GET /users/sign_out" do
      get "/users/sign_out"

      expect(response).to have_http_status(:not_found)
      expect(signed_in?).to be(true)
    end
  end

  describe "CSRF protection enabled" do
    around { |example| with_forgery_protection { example.run } }

    it "rejects POST /users/sign_in without a valid token and opens no session" do
      create_user(email: email)
      sign_in_via_form(email: email)

      expect(response).to have_http_status(:unprocessable_entity)
      expect(signed_in?).to be(false)
    end

    it "rejects POST /users without a valid token and creates no user" do
      params = { user: { pseudo: "Player", email: email, password: valid_password, password_confirmation: valid_password } }

      expect { post "/users", params: params }.not_to change { User.count }
      expect(response).to have_http_status(:unprocessable_entity)
    end

    it "rejects POST /users/sign_in with a forged token" do
      create_user(email: email)
      post "/users/sign_in", params: { authenticity_token: "forged", user: { email: email, password: valid_password } }

      expect(response).to have_http_status(:unprocessable_entity)
      expect(signed_in?).to be(false)
    end

    it "accepts the same sign-in with the token rendered in the form (control)" do
      create_user(email: email)
      token = csrf_token_from("/users/sign_in")
      post "/users/sign_in", params: { authenticity_token: token, user: { email: email, password: valid_password } }

      expect(response).to have_http_status(:found)
      expect(signed_in?).to be(true)
    end

    it "accepts the same sign-up with the token rendered in the form (control)" do
      token = csrf_token_from("/users/sign_up", action: "/users")
      params = { authenticity_token: token, user: { pseudo: "Player", email: email, password: valid_password, password_confirmation: valid_password } }

      expect { post "/users", params: params }.to change { User.count }.by(1)
    end
  end
end

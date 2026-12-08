require "rails_helper"

# Acceptance (Trello Ru1jVJdL: "[Mise en service] Retirer la route Devise
# DELETE /users (suppression de compte brute, sans anonymisation)").
#
# A signed-in account sending the default Devise cancellation request, with a
# valid CSRF token as a real browser would, gets a 404: the account is neither
# deleted nor modified and the session stays open.
RSpec.describe "Default Devise account deletion is not reachable", type: :request do
  include AccountsHelpers

  let!(:account) { create_user(email: "keeper@example.com") }

  # Snapshot of the attributes that a deletion or an update would change.
  def snapshot(user)
    user.reload.attributes.slice("id", "email", "pseudo", "encrypted_password")
  end

  # CSRF token rendered in the meta tags of a page of the signed-in account.
  def csrf_meta_token
    get dashboard_path
    response.body[/<meta name="csrf-token" content="([^"]+)"/, 1]
  end

  def forged_requests(token)
    {
      "DELETE /users" => -> { delete "/users", headers: { "X-CSRF-Token" => token } },
      "DELETE /users with the token as a form field" => -> { delete "/users", params: { authenticity_token: token } },
      "DELETE /users.json" => lambda {
        delete "/users.json", headers: { "X-CSRF-Token" => token, "ACCEPT" => "application/json" }
      },
      "POST /users with _method=delete" => -> { post "/users", params: { _method: "delete", authenticity_token: token } }
    }
  end

  describe "criterion 1: given a signed-in account without any party, when it sends DELETE /users " \
           "with a valid CSRF token, then the answer is a 404, the account still exists unchanged " \
           "(e-mail, pseudo, password) and its session stays open" do
    # Signs in first, then turns CSRF protection on as in production: every
    # request of the example must carry the token of the signed-in session.
    around do |example|
      sign_in_via_form(email: account.email)
      with_forgery_protection { example.run }
    end

    it "answers 404 to DELETE /users" do
      token = csrf_meta_token
      expect(token).to be_present

      delete "/users", headers: { "X-CSRF-Token" => token }

      expect(response).to have_http_status(:not_found)
    end

    it "keeps the account unchanged after DELETE /users" do
      before = snapshot(account)

      delete "/users", headers: { "X-CSRF-Token" => csrf_meta_token }

      expect(User.exists?(account.id)).to be(true)
      expect(snapshot(account)).to eq(before)
      expect(User.find(account.id).valid_password?(valid_password)).to be(true)
    end

    it "keeps the session open after DELETE /users" do
      delete "/users", headers: { "X-CSRF-Token" => csrf_meta_token }

      expect(signed_in?).to be(true)
    end

    it "deletes nothing whatever the shape of the forged request" do
      before = snapshot(account)
      token = csrf_meta_token

      forged_requests(token).each do |label, request|
        expect { request.call }.not_to change(User, :count), "#{label} deleted an account"
        expect(response).not_to be_successful, "#{label} answered #{response.status}"
        expect(response).not_to be_redirect, "#{label} answered #{response.status}"
      end

      expect(snapshot(account)).to eq(before)
      expect(signed_in?).to be(true)
    end

    it "answers 404 to GET /users/cancel and keeps the session open" do
      get "/users/cancel"

      expect(response).to have_http_status(:not_found)
      expect(signed_in?).to be(true)
    end
  end

  describe "criterion 3: sign-up and password change through the kept registration routes " \
           "work as before" do
    it "signs up a visitor through POST /users" do
      expect do
        post "/users", params: { user: { pseudo: "Newcomer", email: "newcomer@example.com",
                                         password: valid_password, password_confirmation: valid_password } }
      end.to change(User, :count).by(1)
    end

    it "lets a signed-in account change its password through PATCH /users" do
      sign_in_via_form(email: account.email)
      new_password = "another long passphrase 84"

      patch "/users", params: { user: { password: new_password, password_confirmation: new_password,
                                        current_password: valid_password } }

      expect(response).to be_redirect
      expect(account.reload.valid_password?(new_password)).to be(true)
    end
  end

  describe "criterion 4: no view offers the default Devise account deletion" do
    it "references neither cancel_user_registration nor a DELETE on the registration path in app/" do
      offending = Dir.glob(Rails.root.join("app/**/*.{rb,erb,jsx,js}")).select do |path|
        File.read(path).match?(/cancel_user_registration|registration_path[^\n]*(?:method:\s*:delete|data-turbo-method="delete"|turbo_method:\s*:delete)/)
      end

      expect(offending.map { |path| Pathname(path).relative_path_from(Rails.root).to_s }).to be_empty
    end
  end
end

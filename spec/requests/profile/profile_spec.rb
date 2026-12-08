require "rails_helper"

# Acceptance (ticket "Profil : consulter son identité et modifier son pseudo,
# identifiant lisible figé (sans IDOR)"). See spec/support/profile_helpers.rb
# for the discovered route and field names.
RSpec.describe "Profile page", type: :request do
  include ProfileHelpers

  let!(:account_a) { create_account(pseudo: "Gaston", email: "a@example.test") }
  let!(:account_b) { create_account(pseudo: "Berthe", email: "b@example.test") }

  it "has a singular profile route, without any account id in its path" do
    expect(profile_path).not_to be_nil
  end

  describe "an anonymous visitor" do
    it "asking for the page is sent to the sign-in page (HTML)" do
      get profile_path

      expect(response).to redirect_to("/users/sign_in")
    end

    it "asking for the page in JSON gets 401" do
      get profile_path, headers: { "ACCEPT" => "application/json" }

      expect(response).to have_http_status(:unauthorized)
    end

    it "sending a modification changes no account and is sent to sign-in" do
      before = [ snapshot(account_a), snapshot(account_b) ]

      patch profile_path, params: { user: { pseudo_column => "Hacked", "pseudo" => "Hacked" } }

      expect(response).to redirect_to("/users/sign_in")
      expect([ snapshot(account_a), snapshot(account_b) ]).to eq(before)
    end

    it "sending a modification in JSON gets 401 and changes nothing" do
      before = snapshot(account_a)

      patch profile_path, params: { user: { pseudo_column => "Hacked" } }, headers: { "ACCEPT" => "application/json" }

      expect(response).to have_http_status(:unauthorized)
      expect(snapshot(account_a)).to eq(before)
    end
  end

  describe "a signed-in user" do
    before { sign_in_account(account_a) }

    it "sees its pseudo and its readable identifier, and no other account" do
      get profile_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Gaston")
      expect(response.body).to include(account_a[readable_id_column(account_a)])
      expect(response.body).not_to include("Berthe")
      expect(response.body).not_to include(account_b.email)
    end

    it "gets a pseudo form" do
      expect(pseudo_field).not_to be_nil
    end

    describe "changing its pseudo" do
      it "shows « Éloïse » and still the same readable identifier" do
        column = readable_id_column(account_a)
        User.where(id: account_a.id).update_all(column => "#GAN-4821")
        action, name = pseudo_field

        update_profile(action, name => "Éloïse")
        get profile_path

        expect(response.body).to include("Éloïse")
        expect(response.body).to include("#GAN-4821")
        expect(User.find(account_a.id)[column]).to eq("#GAN-4821")
      end

      [ [ "empty", "" ], [ "made of spaces", "   " ] ].each do |label, value|
        it "refuses a pseudo #{label}, keeps the old pseudo and shows an error from fr.yml" do
          action, name = pseudo_field

          update_profile(action, name => value)

          expect(User.find(account_a.id)[pseudo_column]).to eq("Gaston")
          expect(response.body).to include(I18n.t("errors.messages.blank"))
          expect(response.body).not_to include("translation missing")
        end
      end
    end

    describe "sending a new readable identifier" do
      it "leaves the readable identifier unchanged" do
        column = readable_id_column(account_a)
        original = account_a[column]
        action, name = pseudo_field

        update_profile(action, name => "Éloïse", column => "#ADM-0001", "user[#{column}]" => "#ADM-0001")

        expect(User.find(account_a.id)[column]).to eq(original)
      end
    end

    describe "a forged modification carrying the technical id of another account" do
      %w[id user_id user[id]].each do |forged_key|
        it "modifies only the signed-in account when #{forged_key} targets B" do
          before_b = snapshot(account_b)
          action, name = pseudo_field

          update_profile(action, name => "Éloïse", forged_key => account_b.id.to_s)

          expect(snapshot(account_b)).to eq(before_b)
          expect(User.find(account_a.id)[pseudo_column]).to eq("Éloïse")
        end
      end

      it "does not let the path itself designate another account (no :id route under the profile)" do
        paths = Rails.application.routes.routes.map { |route| route.path.spec.to_s }

        expect(paths.grep(%r{\A#{Regexp.escape(profile_path.to_s)}/:id|users/:id|accounts/:id})).to be_empty
      end
    end

    describe "changing the e-mail or the password" do
      it "refuses a new e-mail without the current password" do
        action, name = email_field

        update_profile(action, name => "new@example.test")

        expect(User.find(account_a.id).email).to eq("a@example.test")
      end

      it "refuses a new e-mail with a wrong current password" do
        action, name = email_field
        _, current = current_password_field

        update_profile(action, name => "new@example.test", current => "wrong password value")

        expect(User.find(account_a.id).email).to eq("a@example.test")
      end

      it "refuses a new password without the current password, the old one stays valid" do
        action, name = new_password_field
        digest = User.find(account_a.id).encrypted_password

        update_profile(action, name => "brand new passphrase 42", confirmation_name(name) => "brand new passphrase 42")

        expect(User.find(account_a.id).encrypted_password).to eq(digest)
        expect(User.find(account_a.id).valid_password?(ProfileHelpers::PASSWORD)).to be(true)
      end

      it "refuses a new password with a wrong current password, the old one stays valid" do
        action, name = new_password_field
        _, current = current_password_field
        digest = User.find(account_a.id).encrypted_password

        update_profile(action, name => "brand new passphrase 42", current => "wrong password value")

        expect(User.find(account_a.id).encrypted_password).to eq(digest)
      end

      it "accepts a new e-mail with the right current password (control)" do
        action, name = email_field
        _, current = current_password_field

        update_profile(action, name => "new@example.test", current => ProfileHelpers::PASSWORD)

        expect(User.find(account_a.id).email).to eq("new@example.test")
      end
    end
  end
end

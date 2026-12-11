require "rails_helper"

# Acceptance (account theme preference): the signed-in account edits its own
# preference from the profile, over HTTP with CSRF; forged parameters are
# ignored; a visitor is redirected to sign-in; an invalid value changes nothing.
RSpec.describe "Theme preference update", type: :request do
  include ThemePreferenceHelpers
  include AccountsHelpers

  let!(:account) { themed_user("system", pseudo: "Mine") }
  let!(:other) { themed_user("system", pseudo: "Other") }

  context "when signed in" do
    before { sign_in_as(account) }

    it "offers the three choices on the profile page" do
      _form, field = theme_form_and_field
      expect(field).not_to be_nil
      values = Nokogiri::HTML(response.body).css("[name='#{field["name"]}']").flat_map do |node|
        node.name == "select" ? node.css("option").map { |o| o["value"] } : [ node["value"] ]
      end
      expect(values).to include(*ThemePreferenceHelpers::VALUES)
    end

    %w[light dark system].each do |value|
      it "stores #{value} on the current account" do
        account.update_columns(theme_column => "dark") if value == "system"
        submit_theme(value)
        expect(stored_theme(account)).to eq(value)
      end
    end

    it "does not change another account when a user_id is forged" do
      submit_theme("dark", extra: { "user_id" => other.id, "id" => other.id, "user[id]" => other.id })
      expect([ stored_theme(account), stored_theme(other) ]).to eq(%w[dark system])
    end

    it "ignores a forged account identifier in the form parameters" do
      submit_theme("light", extra: { "user[user_id]" => other.id, "user[email]" => "stolen@example.test" })
      expect(stored_theme(other)).to eq("system")
      expect(User.find(account.id).email).to eq(account.email)
    end

    it "ignores a non permitted attribute" do
      submit_theme("dark", extra: { "user[readable_id]" => "#HAK-0000", "user[locked_at]" => Time.current.iso8601 })
      user = User.find(account.id)
      expect([ user.readable_id, user.locked_at ]).to eq([ account.readable_id, nil ])
    end

    it "refuses an invalid value with an error and changes nothing" do
      account.update_columns(theme_column => "light")
      submit_theme("sepia")
      expect(response.status).to be >= 400
      expect(stored_theme(account)).to eq("light")
    end

    it "is protected by CSRF: a mutation without token changes nothing" do
      with_forgery_protection do
        submit_theme("dark", token: false)
      end
      expect(stored_theme(account)).to eq("system")
    end

    it "accepts the mutation with the page token under CSRF protection" do
      with_forgery_protection do
        submit_theme("dark")
      end
      expect(stored_theme(account)).to eq("dark")
    end
  end

  context "when not signed in" do
    it "redirects a visitor to the sign-in page and changes nothing" do
      sign_in_as(account)
      form, field = theme_form_and_field
      action = form["action"].presence || "/profil"
      verb = (form.at_css("input[name=_method]")&.[]("value") || form["method"] || "post").downcase
      delete "/users/sign_out"
      public_send(verb, action, params: { field["name"] => "dark" })
      expect(response).to redirect_to("/users/sign_in")
      expect(stored_theme(account)).to eq("system")
    end
  end
end

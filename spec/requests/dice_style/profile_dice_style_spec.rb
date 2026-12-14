require "rails_helper"

# Acceptance (dice style preference), profile: the form offers the setting,
# the update is an HTTP PATCH under CSRF, touches only the signed-in account,
# ignores a forged user_id and shows a validation error for an unknown value.
RSpec.describe "Profile dice style", type: :request do
  include AccountsHelpers

  PROFILE_DICE_COLORS = %w[accent graphite ivory forest midnight blood amber violet].freeze
  PROFILE_DICE_FINISHES = %w[mat verre metal nacre].freeze

  let!(:account) { create(:user) }
  let!(:other) { create(:user) }

  around { |example| with_forgery_protection { example.run } }

  def sign_in(user)
    post "/users/sign_in", params: { authenticity_token: csrf_token_from("/users/sign_in"),
                                     user: { email: user.email, password: valid_password } }
  end

  def patch_profile(params = {}, token: nil, **rest)
    params = params.merge(rest)
    token ||= csrf_token_from(profile_path, action: profile_path)
    patch profile_path, params: params.merge(authenticity_token: token)
  end

  def field_values(name)
    doc = Nokogiri::HTML(response.body)
    doc.css("[name='#{name}']").flat_map { |node| node.name == "select" ? node.css("option").map { |o| o["value"] } : [ node["value"] ] }
  end

  describe "the profile page" do
    before { sign_in(account); get profile_path }

    it "offers a dice colour setting with the eight hues, in the profile form (HTTP field user[dice_color])" do
      expect(field_values("user[dice_color]")).to include(*PROFILE_DICE_COLORS)
    end

    it "offers a dice finish setting with the four finishes (HTTP field user[dice_finish])" do
      expect(field_values("user[dice_finish]")).to include(*PROFILE_DICE_FINISHES)
    end

    it "sits inside a form that PATCHes the profile with a CSRF token" do
      form = Nokogiri::HTML(response.body).css("form").find { |f| f.at_css("[name='user[dice_color]']") }
      expect(form).not_to be_nil
      expect(form["action"]).to eq(profile_path)
      expect(form.at_css("input[name='_method']")&.[]("value")).to eq("patch")
      expect(form.at_css("input[name=authenticity_token]")).not_to be_nil
    end

    it "preselects the current choice (accent and mat by default)" do
      doc = Nokogiri::HTML(response.body)
      checked = doc.css("[name='user[dice_color]'][checked], select[name='user[dice_color]'] option[selected]").map { |n| n["value"] }
      expect(checked).to eq([ "accent" ])
    end
  end

  describe "updating the style" do
    before { sign_in(account) }

    it "saves a colour and a finish and redirects to the profile" do
      patch_profile(user: { dice_color: "violet", dice_finish: "nacre" })

      expect(response).to redirect_to(profile_path)
      expect(account.reload.slice(:dice_color, :dice_finish).values).to eq(%w[violet nacre])
    end

    it "does not need the current password" do
      patch_profile(user: { dice_color: "forest" })
      expect(account.reload.dice_color).to eq("forest")
    end

    it "is refused without a CSRF token and changes nothing" do
      get profile_path
      patch profile_path, params: { user: { dice_color: "blood" } }
      expect(response).not_to have_http_status(:ok)
      expect(response).not_to redirect_to(profile_path)
      expect(account.reload.dice_color).to eq("accent")
    end

    it "touches only the signed-in account when user_id / id target another account" do
      before = other.reload.attributes
      patch_profile({ user: { dice_color: "amber", user_id: other.id, id: other.id }, user_id: other.id, id: other.id })

      expect(account.reload.dice_color).to eq("amber")
      expect(other.reload.attributes).to eq(before)
    end

    it "shows a validation error and keeps the old value for a colour outside the list" do
      patch_profile(user: { dice_color: "pink" })

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include(ERB::Util.html_escape(I18n.t("errors.messages.inclusion")))
      expect(response.body).not_to include("translation missing")
      expect(account.reload.dice_color).to eq("accent")
    end

    it "shows a validation error and keeps the old value for a finish outside the list" do
      patch_profile(user: { dice_finish: "chrome" })

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include(ERB::Util.html_escape(I18n.t("errors.messages.inclusion")))
      expect(account.reload.dice_finish).to eq("mat")
    end
  end

  it "refuses an anonymous update and changes nothing" do
    patch profile_path, params: { authenticity_token: csrf_token_from("/users/sign_in"),
                                  user: { dice_color: "blood" }, user_id: account.id }
    expect(response.status).to be_in([ 302, 401, 422 ])
    expect(account.reload.dice_color).to eq("accent")
  end
end

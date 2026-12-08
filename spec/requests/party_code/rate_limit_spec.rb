require "rails_helper"

# Acceptance (ticket "Code de partie partageable"), criterion 5 and the security requirements 1 and "limite sur les invitations nominatives": 10 requests per
# 3 minutes, per IP and per signed-in account on the code entry, per signed-in
# account on POST /parties/:party_id/invitations. The counters live in
# Rails.cache, cleared before every example (spec/support/rate_limit_reset.rb).
# The contract is at the top of spec/support/party_code_helpers.rb.
RSpec.describe "Party code: rate limiting", type: :request do
  include AccountsHelpers
  include PartyMembershipHelpers
  include PartyCodeHelpers
  include PartyInvitationHelpers
  include ActiveSupport::Testing::TimeHelpers

  let(:party) { create(:party, :ready, name: "Table A") }
  let!(:game_master) { gm_of(party) }
  let!(:code) { issue_code_for(party, game_master) }
  let(:unknown) { "Zz9Zz9Zz9Zz9Zz9Z" }

  around { |example| with_forgery_protection { example.run } }

  after { travel_back }

  def ip(index) = "198.51.100.#{index + 10}"

  describe "code entry, per IP" do
    let(:joiner) { create(:user) }

    before { sign_in_through_form(joiner) }

    it "refuses the 11th entry of the same IP within 3 minutes with 429, even for a valid code" do
      token = page_csrf_token
      10.times { post_join(unknown, token: token, ip: "198.51.100.7") }
      expect(response).to have_http_status(:unprocessable_content)

      post_join(code, token: token, ip: "198.51.100.7")

      expect(response).to have_http_status(:too_many_requests)
      expect(membership_of(party, joiner)).to be_nil
    end

    it "counts valid entries like invalid ones" do
      token = page_csrf_token
      10.times { post_join(code, token: token, ip: "198.51.100.7") }

      post_join(unknown, token: token, ip: "198.51.100.7")

      expect(response).to have_http_status(:too_many_requests)
    end

    it "refuses another account entering from the same IP once that IP reached 10 entries" do
      token = page_csrf_token
      10.times { post_join(unknown, token: token, ip: "198.51.100.7") }
      other_joiner = create(:user)

      switch_account_through_form(other_joiner)
      post_join(code, ip: "198.51.100.7")

      expect(response).to have_http_status(:too_many_requests)
      expect(membership_of(party, other_joiner)).to be_nil
    end

    it "accepts again once the 3 minutes have passed" do
      token = page_csrf_token
      10.times { post_join(unknown, token: token, ip: "198.51.100.7") }

      travel 3.minutes + 1.second
      post_join(code, token: token, ip: "198.51.100.7")

      expect(response).to have_http_status(:created)
    end
  end

  describe "code entry, per signed-in account (enumeration spread over many IPs)" do
    let(:joiner) { create(:user) }

    it "refuses the 11th entry of the same account even from 11 different IPs" do
      sign_in_through_form(joiner)
      token = page_csrf_token
      10.times { |index| post_join(unknown, token: token, ip: ip(index)) }

      post_join(code, token: token, ip: ip(50))

      expect(response).to have_http_status(:too_many_requests)
      expect(membership_of(party, joiner)).to be_nil
    end

    it "does not limit another account entering from a fresh IP" do
      sign_in_through_form(joiner)
      token = page_csrf_token
      10.times { |index| post_join(unknown, token: token, ip: ip(index)) }

      other_joiner = create(:user)
      switch_account_through_form(other_joiner)
      post_join(code, ip: ip(60))

      expect(response).to have_http_status(:created)
      expect(membership_of(party, other_joiner)&.role).to eq("player")
    end
  end

  describe "code entry by a visitor" do
    it "sends the visitor to the sign-in page and consumes neither the code nor a membership" do
      get "/users/sign_in"
      token = response.body[/name="csrf-token" content="([^"]+)"/, 1]

      post_join(code, token: token)

      expect(response.status == 401 || response.redirect?).to be(true)
      expect(pending_codes(party).pluck(:code)).to eq([ code ])
      expect(PartyMembership.where(party_id: party.id).count).to eq(1)
    end
  end

  describe "nominative invitation (POST /parties/:party_id/invitations), per account" do
    let!(:target) { create(:user) }

    before { sign_in_through_form(game_master) }

    it "refuses the 11th request of the game master with 429 and creates nothing" do
      token = page_csrf_token
      10.times { |index| post_invitation(party, "#UNKNOWN-#{index}", token: token) }
      expect(response).to have_http_status(:unprocessable_content)
      before = PartyInvitation.where(kind: :nominative).count

      post_invitation(party, target.readable_id, token: token)

      expect(response).to have_http_status(:too_many_requests)
      expect(PartyInvitation.where(kind: :nominative).count).to eq(before)
    end

    it "limits the account whatever the IP address" do
      token = page_csrf_token
      10.times do |index|
        post invitations_path(party), params: { party_invitation: { readable_id: "#UNKNOWN-#{index}" } },
                                      headers: json_headers(token), env: { "REMOTE_ADDR" => ip(index) }
      end

      post invitations_path(party), params: { party_invitation: { readable_id: target.readable_id } },
                                    headers: json_headers(token), env: { "REMOTE_ADDR" => ip(70) }

      expect(response).to have_http_status(:too_many_requests)
    end

    it "accepts the 10th request" do
      token = page_csrf_token
      9.times { |index| post_invitation(party, "#UNKNOWN-#{index}", token: token) }

      post_invitation(party, target.readable_id, token: token)

      expect(response).to have_http_status(:created)
    end

    it "does not limit another game master" do
      token = page_csrf_token
      10.times { |index| post_invitation(party, "#UNKNOWN-#{index}", token: token) }

      other_party = create(:party, :ready)
      other_gm = gm_of(other_party)
      switch_account_through_form(other_gm)
      post_invitation(other_party, target.readable_id)

      expect(response).to have_http_status(:created)
    end
  end
end

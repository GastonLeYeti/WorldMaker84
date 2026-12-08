require "rails_helper"

# Acceptance (ticket "Durcissement Devise (ADR-10)"): 10 requests per 3 minutes
# and per IP address on sign-in, sign-up and password reset; no e-mail
# confirmation in V1.
RSpec.describe "Rate limiting of the public account entries", type: :request do
  include LockableHelpers
  include ActiveSupport::Testing::TimeHelpers

  let(:ip) { "198.51.100.7" }

  before do
    reset_rate_limits
    ActionMailer::Base.deliveries.clear
  end

  after { travel_back }

  def burst(times)
    times.times { |index| yield index }
  end

  describe "sign-in" do
    let!(:account) { create_account }

    it "refuses the 11th request of the same IP within 3 minutes with 429, even with valid credentials" do
      burst(10) { |index| attempt_sign_in("unknown#{index}@example.test", "wrong", ip: ip) }

      attempt_sign_in(account.email, valid_password, ip: ip)

      expect(response).to have_http_status(:too_many_requests)
    end

    it "opens no session for the refused request" do
      burst(10) { |index| attempt_sign_in("unknown#{index}@example.test", "wrong", ip: ip) }
      attempt_sign_in(account.email, valid_password, ip: ip)

      expect(signed_in?).to be(false)
    end

    it "processes the same request normally from another IP address" do
      burst(10) { |index| attempt_sign_in("unknown#{index}@example.test", "wrong", ip: ip) }

      attempt_sign_in(account.email, valid_password, ip: "198.51.100.99")

      expect(response).to have_http_status(:redirect)
      expect(signed_in?).to be(true)
    end

    it "accepts 10 requests within 3 minutes (the limit is the 11th)" do
      burst(10) { |index| attempt_sign_in("unknown#{index}@example.test", "wrong", ip: ip) }

      expect(response).not_to have_http_status(:too_many_requests)
    end

    it "processes a valid request again once more than 3 minutes passed since the first of the 10" do
      start = Time.current
      burst(10) { |index| attempt_sign_in("unknown#{index}@example.test", "wrong", ip: ip) }
      travel_to(start + 3.minutes + 5.seconds)

      attempt_sign_in(account.email, valid_password, ip: ip)

      expect(response).not_to have_http_status(:too_many_requests)
      expect(signed_in?).to be(true)
    end
  end

  describe "sign-up" do
    it "refuses the 11th request of the same IP with 429, creates no account" do
      extras = sign_up_extras
      burst(10) { |index| sign_up("player#{index}@example.test", ip: ip, extras: extras) }

      expect { sign_up("eleventh@example.test", ip: ip, extras: extras) }.not_to change(User, :count)
      expect(response).to have_http_status(:too_many_requests)
    end
  end

  describe "password reset request" do
    it "refuses the 11th request of the same IP with 429, sends no e-mail" do
      create_account(email: "known@example.test")
      burst(10) { request_reset("known@example.test", ip: ip) }
      sent = ActionMailer::Base.deliveries.size

      request_reset("known@example.test", ip: ip)

      expect(response).to have_http_status(:too_many_requests)
      expect(ActionMailer::Base.deliveries.size).to eq(sent)
    end
  end

  describe "no e-mail confirmation in V1" do
    it "lets a new account sign in right after sign-up, with no e-mail sent" do
      extras = sign_up_extras
      sign_up("fresh@example.test", ip: ip, extras: extras)
      expect(ActionMailer::Base.deliveries).to be_empty
      delete "/users/sign_out"

      attempt_sign_in("fresh@example.test", valid_password, ip: "198.51.100.20")

      expect(signed_in?).to be(true)
      expect(ActionMailer::Base.deliveries).to be_empty
    end
  end
end

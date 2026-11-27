require "rails_helper"

# Acceptance (ticket "Durcissement Devise (ADR-10)"): an account is locked for
# one hour after 10 consecutive wrong passwords, then unlocked automatically;
# a successful sign-in resets the count; a locked account cannot be told apart
# from an unknown address.
RSpec.describe "Account locking", type: :request do
  include LockableHelpers
  include ActiveSupport::Testing::TimeHelpers

  before { reset_rate_limits }
  after { travel_back }

  let!(:account) { create_account }

  def fail_sign_in(times, email: account.email)
    times.times { attempt_sign_in(email, "wrong password #{SecureRandom.hex(3)}", ip: fresh_ip) }
  end

  describe "configuration" do
    it "locks after 10 failed attempts" do
      expect(Devise.maximum_attempts).to eq(10)
    end

    it "locks by counting failed attempts" do
      expect(Devise.lock_strategy).to eq(:failed_attempts)
    end

    it "unlocks automatically by time, after one hour, and never by e-mail" do
      expect(Devise.unlock_strategy).to eq(:time)
      expect(Devise.unlock_in).to eq(1.hour)
    end

    it "keeps the unlock-by-e-mail endpoint unrouted" do
      expect { Rails.application.routes.recognize_path("/users/unlock", method: "GET") }
        .to raise_error(ActionController::RoutingError)
    end
  end

  describe "after 10 consecutive wrong passwords" do
    before { fail_sign_in(10) }

    it "opens no session on the 11th attempt with the right password" do
      attempt_sign_in(account.email, valid_password, ip: fresh_ip)

      expect(signed_in?).to be(false)
    end

    it "answers exactly as for an unknown address (status, redirection, message)" do
      attempt_sign_in(account.email, valid_password, ip: fresh_ip)
      locked = observable(response)
      attempt_sign_in("nobody@example.test", valid_password, ip: fresh_ip)

      expect(observable(response)).to eq(locked)
    end

    it "reveals nothing about the lock in the answer" do
      attempt_sign_in(account.email, valid_password, ip: fresh_ip)

      expect(response.body).not_to match(/verrouill|locked|bloqu/i)
    end

    it "marks the account as locked in the database" do
      expect(account.reload.access_locked?).to be(true)
    end
  end

  describe "automatic unlocking after one hour" do
    it "refuses the right password 59 minutes after the lock, then accepts it 61 minutes after, with no manual action" do
      fail_sign_in(10)
      locked_at = Time.current

      travel_to(locked_at + 59.minutes)
      attempt_sign_in(account.email, valid_password, ip: fresh_ip)
      expect(signed_in?).to be(false)

      travel_to(locked_at + 61.minutes)
      attempt_sign_in(account.email, valid_password, ip: fresh_ip)
      expect(signed_in?).to be(true)
    end
  end

  describe "the count of consecutive failures" do
    it "is reset by a successful sign-in" do
      fail_sign_in(9)
      attempt_sign_in(account.email, valid_password, ip: fresh_ip)
      expect(signed_in?).to be(true)
      delete "/users/sign_out"
      fail_sign_in(9)

      attempt_sign_in(account.email, valid_password, ip: fresh_ip)

      expect(signed_in?).to be(true)
    end

    it "does not lock the account after only 9 wrong passwords" do
      fail_sign_in(9)

      expect(account.reload.access_locked?).to be(false)
    end
  end
end

require "rails_helper"

# Acceptance (ticket "[Sécurité] Profil : prévenir l'ancienne adresse lors d'un
# changement d'e-mail et limiter les essais de mot de passe"): the previous
# address is warned of an e-mail change, and PATCH/DELETE /profil are limited to
# 10 requests per 3 minutes and per IP address (429 beyond).
RSpec.describe "Profile hardening", type: :request do
  include LockableHelpers
  include ProfileHelpers
  include ActiveSupport::Testing::TimeHelpers

  let(:ip) { "198.51.100.42" }
  let(:old_address) { "old-owner@example.test" }
  let(:new_address) { "new-owner@example.test" }
  let!(:account) { create_account(pseudo: "Gaston", email: old_address) }

  before do
    reset_rate_limits
    sign_in_account(account)
    ActionMailer::Base.deliveries.clear
  end

  def patch_profile(remote_ip: ip, **fields)
    patch "/profil", params: { user: fields }, env: { "REMOTE_ADDR" => remote_ip }
  end

  def wrong_attempt(index)
    patch_profile(email: "attempt#{index}@example.test", current_password: "wrong password #{index}")
  end

  def deliveries_with_subject(subject)
    ActionMailer::Base.deliveries.select { |mail| mail.subject == subject }
  end

  let(:subject_text) { I18n.t("devise.mailer.email_changed.subject") }

  describe "PATCH /profil rate limit" do
    it "answers the 11th request of the same IP within 3 minutes with 429" do
      10.times { |index| wrong_attempt(index) }
      wrong_attempt(10)

      expect(response).to have_http_status(:too_many_requests)
    end

    it "does not refuse the 10th request" do
      10.times { |index| wrong_attempt(index) }

      expect(response).not_to have_http_status(:too_many_requests)
    end

    it "gives the same 429 body whether the password typed was right or wrong" do
      10.times { |index| wrong_attempt(index) }
      patch_profile(email: new_address, current_password: "wrong again")
      wrong_body = response.body
      wrong_status = response.status

      reset_rate_limits
      10.times { |index| wrong_attempt(index) }
      patch_profile(email: new_address, current_password: valid_password)

      expect(response.status).to eq(wrong_status)
      expect(response.body).to eq(wrong_body)
      expect(wrong_body).not_to include("translation missing")
      expect(wrong_body.strip).not_to be_empty
    end

    it "changes nothing when the refused request carried the right password" do
      10.times { |index| wrong_attempt(index) }
      patch_profile(email: new_address, current_password: valid_password)

      expect(account.reload.email).to eq(old_address)
      expect(deliveries_with_subject(subject_text)).to be_empty
    end

    it "serves another IP address normally" do
      10.times { |index| wrong_attempt(index) }
      patch_profile(email: new_address, current_password: valid_password, remote_ip: "198.51.100.77")

      expect(response).not_to have_http_status(:too_many_requests)
      expect(account.reload.email).to eq(new_address)
    end

    it "counts separately from the sign-in limit" do
      9.times { |index| attempt_sign_in("unknown#{index}@example.test", "wrong", ip: ip) }
      patch_profile(pseudo: "Gaston II")

      expect(response).not_to have_http_status(:too_many_requests)
    end

    it "serves a request again once more than 3 minutes passed" do
      start = Time.current
      10.times { |index| wrong_attempt(index) }
      travel_to(start + 3.minutes + 5.seconds) { patch_profile(pseudo: "Later") }

      expect(response).not_to have_http_status(:too_many_requests)
    end
  end

  describe "DELETE /profil rate limit" do
    # A wrong confirmation word keeps the account alive, so a burst of
    # attempts can be counted before the real one.
    def delete_profile(remote_ip: ip, word: "supprimer", password: "wrong password")
      delete "/profil", params: { deletion_confirmation: word, current_password: password },
                        env: { "REMOTE_ADDR" => remote_ip }
    end

    it "answers the 11th request of the same IP within 3 minutes with 429" do
      10.times { delete_profile(word: "nope", password: "wrong") }
      delete_profile

      expect(response).to have_http_status(:too_many_requests)
    end

    it "neither deletes nor anonymises the account when the 11th request is refused" do
      10.times { |index| patch_profile(pseudo: "Name #{index}", current_password: "wrong") }
      before = snapshot(account)
      delete_profile(password: valid_password)

      expect(response).to have_http_status(:too_many_requests)
      expect(snapshot(account)).to eq(before)
    end

    it "shares the counter with PATCH /profil (10 requests per IP for both)" do
      5.times { |index| wrong_attempt(index) }
      5.times { delete "/profil", params: { deletion_confirmation: "nope" }, env: { "REMOTE_ADDR" => ip } }
      wrong_attempt(99)

      expect(response).to have_http_status(:too_many_requests)
    end

    it "does not touch another account when forged with its id" do
      other = create_account(pseudo: "Berthe", email: "berthe@example.test")
      before = snapshot(other)
      11.times { delete "/profil", params: { id: other.id, user_id: other.id, deletion_confirmation: "nope" }, env: { "REMOTE_ADDR" => ip } }

      expect(snapshot(other)).to eq(before)
    end
  end

  describe "e-mail changed notification" do
    it "is sent to the OLD address when the e-mail changes with the right password" do
      patch_profile(email: new_address, current_password: valid_password)

      sent = deliveries_with_subject(subject_text)
      expect(sent.size).to eq(1)
      expect(sent.first.to).to eq([ old_address ])
    end

    it "sends no such e-mail to the NEW address" do
      patch_profile(email: new_address, current_password: valid_password)

      expect(ActionMailer::Base.deliveries.flat_map(&:to)).not_to include(new_address)
    end

    it "sends none when the password typed is wrong (nothing changed)" do
      patch_profile(email: new_address, current_password: "wrong")

      expect(account.reload.email).to eq(old_address)
      expect(deliveries_with_subject(subject_text)).to be_empty
    end

    it "sends none when only the pseudo changes" do
      patch_profile(pseudo: "Gaston II")

      expect(deliveries_with_subject(subject_text)).to be_empty
    end

    it "sends none when only the password changes" do
      patch_profile(password: "a brand new passphrase", password_confirmation: "a brand new passphrase",
                    current_password: valid_password)

      expect(deliveries_with_subject(subject_text)).to be_empty
    end
  end

  describe "e-mail changed message" do
    let(:message) { DeviseMailer.email_changed(account, to: old_address).message }
    let(:parts) { [ message.text_part.body.decoded, message.html_part.body.decoded ] }

    it "has a subject and a body from fr.yml, with no missing translation" do
      expect(message.subject).to eq("L'adresse e-mail de votre compte a été modifiée")
      expect(parts.join).not_to include("translation missing")
      expect(parts.join).to include("Adresse e-mail modifiée")
    end

    it "contains neither the password nor a sign-in link" do
      expect(parts.join).not_to include(valid_password)
      expect(parts.join).not_to include("/users/sign_in")
    end
  end
end
